defmodule PhotoShuffle.FileSystem.LocalTest do
  use ExUnit.Case, async: true

  alias PhotoShuffle.FileSystem.Local

  @test_dir "test/fixtures/images"

  setup do
    # Create test fixture directory and files
    File.mkdir_p!(@test_dir)

    # Create test image files
    for ext <- ~w(.jpg .png .gif .webp .JPEG) do
      File.write!("#{@test_dir}/test#{ext}", "fake image data")
    end

    # Create non-image file
    File.write!("#{@test_dir}/readme.txt", "not an image")

    on_exit(fn ->
      File.rm_rf!("test/fixtures")
    end)

    :ok
  end

  describe "list_images/1" do
    test "returns list of image files" do
      {:ok, images} = Local.list_images(@test_dir)

      assert length(images) == 5
      assert Enum.all?(images, &String.contains?(&1, "test"))
    end

    test "filters out non-image files" do
      {:ok, images} = Local.list_images(@test_dir)

      refute Enum.any?(images, &String.contains?(&1, ".txt"))
    end

    test "returns full paths" do
      {:ok, images} = Local.list_images(@test_dir)

      assert Enum.all?(images, &String.starts_with?(&1, @test_dir))
    end

    test "returns sorted list" do
      {:ok, images} = Local.list_images(@test_dir)

      assert images == Enum.sort(images)
    end

    test "returns error for non-existent directory" do
      assert {:error, :enoent} = Local.list_images("/non/existent/path")
    end
  end

  describe "file_exists?/1" do
    test "returns true for existing file" do
      assert Local.file_exists?("#{@test_dir}/test.jpg")
    end

    test "returns false for non-existent file" do
      refute Local.file_exists?("#{@test_dir}/missing.jpg")
    end
  end

  describe "basename/1" do
    test "returns filename from path" do
      assert Local.basename("/path/to/image.jpg") == "image.jpg"
    end

    test "handles paths with multiple directories" do
      assert Local.basename("/a/b/c/d/file.png") == "file.png"
    end

    test "returns filename when no directory" do
      assert Local.basename("file.jpg") == "file.jpg"
    end
  end
end
