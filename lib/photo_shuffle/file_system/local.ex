defmodule PhotoShuffle.FileSystem.Local do
  @moduledoc """
  Local filesystem implementation of FileSystemBehaviour.

  This module provides real file system operations for production use.
  """

  @behaviour PhotoShuffle.FileSystemBehaviour

  @image_extensions ~w(.jpg .jpeg .png .gif .webp .JPG .JPEG .PNG .GIF .WEBP)

  @impl true
  def list_images(path) do
    case File.ls(path) do
      {:ok, files} ->
        images =
          files
          |> Enum.filter(&image_file?/1)
          |> Enum.map(&Path.join(path, &1))
          |> Enum.sort()

        {:ok, images}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl true
  def file_exists?(path) do
    File.exists?(path)
  end

  @impl true
  def basename(path) do
    Path.basename(path)
  end

  # Private Functions

  defp image_file?(filename) do
    extension =
      filename
      |> Path.extname()

    extension in @image_extensions
  end
end
