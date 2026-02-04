defmodule PhotoShuffleTest do
  use ExUnit.Case, async: true
  doctest PhotoShuffle

  alias PhotoShuffle.Image

  describe "generate_title/1" do
    test "converts IMG_XXXX pattern to generic title" do
      assert PhotoShuffle.generate_title("IMG_5366.jpg") == "Professional Installation Project"
      assert PhotoShuffle.generate_title("IMG_1234.png") == "Professional Installation Project"
      assert PhotoShuffle.generate_title("img_9999.jpeg") == "Professional Installation Project"
    end

    test "converts purely numeric filenames to generic title" do
      assert PhotoShuffle.generate_title("12345.png") == "Project Showcase"
      assert PhotoShuffle.generate_title("001.jpg") == "Project Showcase"
    end

    test "titlecases descriptive filenames with underscores" do
      assert PhotoShuffle.generate_title("beautiful_door_entry.jpg") == "Beautiful Door Entry"
    end

    test "titlecases descriptive filenames with hyphens" do
      assert PhotoShuffle.generate_title("beautiful-door-entry.jpg") == "Beautiful Door Entry"
    end

    test "handles mixed separators" do
      assert PhotoShuffle.generate_title("window_install-denver.jpg") == "Window Install Denver"
    end

    test "returns fallback for empty basename" do
      assert PhotoShuffle.generate_title(".jpg") == "Portfolio Project"
    end
  end

  describe "shuffle_images/2" do
    test "returns empty list for empty input" do
      assert PhotoShuffle.shuffle_images([], 6) == []
    end

    test "returns requested count of images" do
      images = for i <- 1..10, do: Image.new("/img/#{i}.jpg", "Title #{i}", "Windows")
      result = PhotoShuffle.shuffle_images(images, 5)

      assert length(result) == 5
      assert Enum.all?(result, &match?(%Image{}, &1))
    end

    test "returns all images when count exceeds collection size" do
      images = [
        Image.new("/img/1.jpg", "Title 1", "Windows"),
        Image.new("/img/2.jpg", "Title 2", "Windows")
      ]

      result = PhotoShuffle.shuffle_images(images, 10)
      assert length(result) == 2
    end

    test "returns different order on subsequent calls (probabilistic)" do
      images = for i <- 1..20, do: Image.new("/img/#{i}.jpg", "Title #{i}", "Windows")

      # Run multiple times and check that at least one order differs
      results = for _ <- 1..5, do: PhotoShuffle.shuffle_images(images, 20)
      unique_results = Enum.uniq_by(results, fn imgs -> Enum.map(imgs, & &1.src) end)

      # With 20 images and 5 shuffles, we should get different orderings
      assert length(unique_results) > 1
    end

    test "uses default count of 6" do
      images = for i <- 1..10, do: Image.new("/img/#{i}.jpg", "Title #{i}", "Windows")
      result = PhotoShuffle.shuffle_images(images)

      assert length(result) == 6
    end
  end

  describe "hash_path/1" do
    test "returns consistent hash for same path" do
      path = "/path/to/image.jpg"
      assert PhotoShuffle.hash_path(path) == PhotoShuffle.hash_path(path)
    end

    test "returns different hashes for different paths" do
      assert PhotoShuffle.hash_path("/path/a.jpg") != PhotoShuffle.hash_path("/path/b.jpg")
    end

    test "returns non-negative integer" do
      hash = PhotoShuffle.hash_path("/any/path.jpg")
      assert is_integer(hash)
      assert hash >= 0
    end
  end

  describe "smart_location/2" do
    test "returns a valid location from the list" do
      location = PhotoShuffle.smart_location("/path/to/image.jpg", "Windows")
      assert location in PhotoShuffle.locations()
    end

    test "returns consistent location for same path" do
      path = "/path/to/specific_image.jpg"
      location1 = PhotoShuffle.smart_location(path, "Windows")
      location2 = PhotoShuffle.smart_location(path, "Windows")

      assert location1 == location2
    end

    test "category parameter is accepted but reserved" do
      # Same path with different categories should still return same location
      # (category is reserved for future use)
      path = "/path/to/image.jpg"
      assert PhotoShuffle.smart_location(path, "Windows") ==
               PhotoShuffle.smart_location(path, "Exterior")
    end
  end

  describe "locations/0" do
    test "returns a list of location strings" do
      locations = PhotoShuffle.locations()

      assert is_list(locations)
      assert length(locations) > 0
      assert Enum.all?(locations, &is_binary/1)
    end

    test "includes default Colorado locations" do
      locations = PhotoShuffle.locations()

      assert "Denver" in locations
      assert "Boulder" in locations
      assert "Aurora" in locations
    end
  end
end
