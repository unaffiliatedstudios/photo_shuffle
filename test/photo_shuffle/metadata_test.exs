defmodule PhotoShuffle.MetadataTest do
  use ExUnit.Case
  doctest PhotoShuffle.Metadata

  describe "extract_location/1" do
    test "returns error for non-existent file" do
      assert {:error, :file_read_failed} =
               PhotoShuffle.Metadata.extract_location("/non/existent/file.jpg")
    end

    test "returns error for file without EXIF data" do
      # Create a minimal file without EXIF data
      temp_path = "/tmp/test_no_exif_#{:rand.uniform(1000)}.txt"
      File.write!(temp_path, "not an image")

      assert {:error, _reason} = PhotoShuffle.Metadata.extract_location(temp_path)

      File.rm(temp_path)
    end

    test "returns error when image has no location metadata" do
      # This test would require a real image file without GPS data
      # For now, we'll test the error path
      temp_path = "/tmp/test_image_#{:rand.uniform(1000)}.jpg"

      # Create a minimal JPEG (without EXIF)
      # JPEG header: FF D8 FF E0, followed by JFIF marker
      jpeg_data = <<0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00>>
      File.write!(temp_path, jpeg_data)

      result = PhotoShuffle.Metadata.extract_location(temp_path)

      # Should return error since there's no GPS data
      assert match?({:error, _}, result)

      File.rm(temp_path)
    end
  end
end
