defmodule PhotoShuffle.ImageTest do
  use ExUnit.Case, async: true
  doctest PhotoShuffle.Image

  alias PhotoShuffle.Image

  describe "new/4" do
    test "creates an Image struct with required fields" do
      image = Image.new("/images/test.jpg", "Test Title", "Windows")

      assert %Image{} = image
      assert image.src == "/images/test.jpg"
      assert image.title == "Test Title"
      assert image.category == "Windows"
      assert image.location == nil
      assert image.original_path == nil
    end

    test "accepts optional location" do
      image = Image.new("/images/test.jpg", "Test Title", "Windows", location: "Denver")

      assert image.location == "Denver"
    end

    test "accepts optional original_path" do
      image = Image.new("/images/test.jpg", "Test Title", "Windows",
        original_path: "/priv/static/images/test.jpg"
      )

      assert image.original_path == "/priv/static/images/test.jpg"
    end

    test "accepts all optional fields" do
      image = Image.new("/images/test.jpg", "Test Title", "Windows",
        location: "Boulder",
        original_path: "/full/path/test.jpg"
      )

      assert image.location == "Boulder"
      assert image.original_path == "/full/path/test.jpg"
    end
  end

  describe "to_map/1" do
    test "converts Image struct to map" do
      image = Image.new("/images/test.jpg", "Test Title", "Windows",
        location: "Denver",
        original_path: "/full/path.jpg"
      )

      map = Image.to_map(image)

      assert is_map(map)
      assert map.src == "/images/test.jpg"
      assert map.title == "Test Title"
      assert map.category == "Windows"
      assert map.location == "Denver"
      assert map.original_path == "/full/path.jpg"
    end

    test "handles nil optional fields" do
      image = Image.new("/images/test.jpg", "Test Title", "Windows")
      map = Image.to_map(image)

      assert map.location == nil
      assert map.original_path == nil
    end
  end
end
