defmodule PhotoShuffle.ImageTest do
  use ExUnit.Case, async: true

  alias PhotoShuffle.Image

  doctest PhotoShuffle.Image

  test "new/4 sets the optional fields" do
    image = Image.new("/a.jpg", "A", "Any", location: "Denver", original_path: "/srv/a.jpg")

    assert image.location == "Denver"
    assert image.original_path == "/srv/a.jpg"
  end

  test "to_map/1 returns a plain map with every field" do
    image =
      Image.new("/a.jpg", "A", "Any",
        location: "Denver",
        original_path: "/srv/a.jpg",
        metadata: %{price: 12}
      )

    assert Image.to_map(image) == %{
             src: "/a.jpg",
             title: "A",
             category: "Any",
             location: "Denver",
             original_path: "/srv/a.jpg",
             metadata: %{price: 12}
           }
  end
end
