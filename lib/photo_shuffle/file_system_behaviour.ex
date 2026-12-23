defmodule PhotoShuffle.FileSystemBehaviour do
  @moduledoc """
  Behaviour for file system operations.

  This behaviour defines the contract for file system operations used by PhotoShuffle.
  By using a behaviour, we can mock file operations in tests.

  ## Implementation

  The default implementation is `PhotoShuffle.FileSystem.Local` which uses actual
  file system operations. In tests, you can use a mock implementation via Mox.
  """

  @doc """
  Lists all image files in the given directory.

  Returns `{:ok, [String.t()]}` with a list of image file paths,
  or `{:error, term()}` if the operation fails.
  """
  @callback list_images(path :: String.t()) ::
              {:ok, [String.t()]} | {:error, term()}

  @doc """
  Lists all image files in the given directory, with options.

  Options:

    * `:recursive` - Whether to include images in subdirectories (default: `false`)

  This callback is optional. It is only needed to support the `:recursive` option of
  `PhotoShuffle.process_images/3`.
  """
  @callback list_images(path :: String.t(), opts :: keyword()) ::
              {:ok, [String.t()]} | {:error, term()}

  @optional_callbacks list_images: 2

  @doc """
  Checks if a file exists at the given path.
  """
  @callback file_exists?(path :: String.t()) :: boolean()

  @doc """
  Gets the base name of a file from a path.
  """
  @callback basename(path :: String.t()) :: String.t()
end
