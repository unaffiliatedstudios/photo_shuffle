defmodule PhotoShuffle.FileSystem.LocalTest do
  use ExUnit.Case, async: true

  alias PhotoShuffle.FileSystem.Local

  @moduletag :tmp_dir

  defp touch(dir, name) do
    path = Path.join(dir, name)
    File.write!(path, "")
    path
  end

  describe "list_images/1" do
    test "returns full paths of supported images, sorted", %{tmp_dir: dir} do
      names = ~w(f.WEBP e.webp d.gif c.png b.jpeg a.jpg)
      paths = Enum.map(names, &touch(dir, &1))

      assert Local.list_images(dir) == {:ok, Enum.sort(paths)}
    end

    test "ignores files that are not images", %{tmp_dir: dir} do
      for name <- ~w(notes.txt noextension photo.jpg.bak .jpg), do: touch(dir, name)

      assert Local.list_images(dir) == {:ok, []}
    end

    test "returns an error for a missing directory", %{tmp_dir: dir} do
      assert Local.list_images(Path.join(dir, "missing")) == {:error, :enoent}
    end

    test "returns an error when given a file", %{tmp_dir: dir} do
      assert Local.list_images(touch(dir, "a.jpg")) == {:error, :enotdir}
    end

    test "matches extensions case-insensitively", %{tmp_dir: dir} do
      path = touch(dir, "photo.Jpg")
      assert Local.list_images(dir) == {:ok, [path]}
    end

    test "ignores directories whose name looks like an image", %{tmp_dir: dir} do
      File.mkdir!(Path.join(dir, "album.jpg"))
      assert Local.list_images(dir) == {:ok, []}
    end
  end

  describe "list_images/2 with :recursive" do
    test "includes images at every depth, sorted", %{tmp_dir: dir} do
      File.mkdir_p!(Path.join(dir, "album.jpg/deep"))
      paths = Enum.map(~w(z.jpg album.jpg/b.jpg album.jpg/deep/a.png), &touch(dir, &1))
      touch(dir, "album.jpg/notes.txt")

      assert Local.list_images(dir, recursive: true) == {:ok, Enum.sort(paths)}
    end

    test "does not follow symlinked directories", %{tmp_dir: dir} do
      path = touch(dir, "a.jpg")
      File.ln_s!(dir, Path.join(dir, "loop"))

      assert Local.list_images(dir, recursive: true) == {:ok, [path]}
    end

    test "returns an error for a missing directory", %{tmp_dir: dir} do
      assert Local.list_images(Path.join(dir, "missing"), recursive: true) == {:error, :enoent}
    end
  end

  test "file_exists?/1 reports whether the path exists", %{tmp_dir: dir} do
    assert Local.file_exists?(touch(dir, "a.jpg"))
    refute Local.file_exists?(Path.join(dir, "missing.jpg"))
  end

  test "basename/1 returns the final path component" do
    assert Local.basename("/path/to/a.jpg") == "a.jpg"
  end
end
