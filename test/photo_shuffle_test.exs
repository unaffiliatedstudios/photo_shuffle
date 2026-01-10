defmodule PhotoShuffleTest do
  use ExUnit.Case
  doctest PhotoShuffle
  doctest PhotoShuffle.Image

  describe "shuffle_images/2" do
    test "returns empty list for empty input" do
      assert PhotoShuffle.shuffle_images([], 6) == []
    end

    test "returns all images when count is greater than list size" do
      images = [
        PhotoShuffle.Image.new("/img1.jpg", "Image 1", "Test"),
        PhotoShuffle.Image.new("/img2.jpg", "Image 2", "Test")
      ]

      result = PhotoShuffle.shuffle_images(images, 10)
      assert length(result) == 2
    end

    test "returns requested count when available" do
      images =
        Enum.map(1..20, fn i ->
          PhotoShuffle.Image.new("/img#{i}.jpg", "Image #{i}", "Test")
        end)

      result = PhotoShuffle.shuffle_images(images, 6)
      assert length(result) == 6
    end
  end

  describe "generate_title/1" do
    test "converts IMG_XXXX pattern to professional title" do
      assert PhotoShuffle.generate_title("IMG_5366.jpg") == "Professional Installation Project"
      assert PhotoShuffle.generate_title("img_1234.png") == "Professional Installation Project"
    end

    test "converts numeric filenames to project showcase" do
      assert PhotoShuffle.generate_title("12345.jpg") == "Project Showcase"
    end

    test "converts descriptive filenames to title case" do
      assert PhotoShuffle.generate_title("beautiful-door-entry.jpg") == "Beautiful Door Entry"
      assert PhotoShuffle.generate_title("window_installation.png") == "Window Installation"
    end

    test "handles filenames without extensions" do
      assert PhotoShuffle.generate_title("test-image") == "Test Image"
    end
  end

  describe "hash_path/1" do
    test "returns consistent hash for same path" do
      hash1 = PhotoShuffle.hash_path("/path/to/image.jpg")
      hash2 = PhotoShuffle.hash_path("/path/to/image.jpg")
      assert hash1 == hash2
    end

    test "returns different hashes for different paths" do
      hash1 = PhotoShuffle.hash_path("/path/to/image1.jpg")
      hash2 = PhotoShuffle.hash_path("/path/to/image2.jpg")
      assert hash1 != hash2
    end

    test "returns non-negative integer" do
      hash = PhotoShuffle.hash_path("/any/path.jpg")
      assert is_integer(hash)
      assert hash >= 0
    end
  end

  describe "smart_location/2" do
    test "returns deterministic location for same path" do
      location1 = PhotoShuffle.smart_location("/path/to/image.jpg", "Test")
      location2 = PhotoShuffle.smart_location("/path/to/image.jpg", "Test")
      assert location1 == location2
    end

    test "returns location from available locations list" do
      location = PhotoShuffle.smart_location("/any/path.jpg", "Test")
      assert location in PhotoShuffle.locations()
    end
  end

  describe "locations/0" do
    test "returns non-empty list of locations" do
      locations = PhotoShuffle.locations()
      assert is_list(locations)
      assert length(locations) > 0
    end
  end
end
