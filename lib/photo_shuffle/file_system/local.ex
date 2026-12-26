defmodule PhotoShuffle.FileSystem.Local do
  @moduledoc """
  Local filesystem implementation of FileSystemBehaviour.

  This module provides real file system operations for production use.
  """

  @behaviour PhotoShuffle.FileSystemBehaviour

  @image_extensions ~w(.jpg .jpeg .png .gif .webp)

  @doc """
  Lists the image files in a directory, sorted by path.

  Extensions are matched case-insensitively, and only files are returned.

  ## Options

    * `:recursive` - Whether to include images in subdirectories (default: `false`).
      Symlinked subdirectories are not followed. If any subdirectory cannot be read,
      its error is returned
  """
  @impl true
  def list_images(path, opts \\ []) do
    with {:ok, images} <- collect_images(path, Keyword.get(opts, :recursive, false)) do
      {:ok, Enum.sort(images)}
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

  defp collect_images(directory, recursive?) do
    with {:ok, names} <- File.ls(directory) do
      names
      |> Enum.map(&Path.join(directory, &1))
      |> Enum.reduce_while({:ok, []}, fn path, {:ok, images} ->
        case images_at(path, recursive?) do
          {:ok, found} -> {:cont, {:ok, found ++ images}}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)
    end
  end

  defp images_at(path, recursive?) do
    cond do
      image_file?(path) -> {:ok, [path]}
      recursive? and directory?(path) -> collect_images(path, recursive?)
      true -> {:ok, []}
    end
  end

  defp image_file?(path) do
    String.downcase(Path.extname(path)) in @image_extensions and File.regular?(path)
  end

  # Uses lstat so that symlinks are not followed, which could loop forever.
  defp directory?(path) do
    match?({:ok, %File.Stat{type: :directory}}, File.lstat(path))
  end
end
