defmodule PhotoShuffle do
  @moduledoc """
  Prepares collections of images for presentation.

  PhotoShuffle works in three steps:

  - **Discovery** - finds image files and keeps their relative paths
  - **Metadata** - generates titles and URLs, and attaches metadata your application defines
  - **Selection** - shuffles a collection and limits its size for display

  It suits any image collection: photography galleries, product catalogs, property listings,
  menus, travel sites, event albums or portfolios. Your application decides what an image
  represents. PhotoShuffle does not read or change image contents.

  ## Installation

  Add `photo_shuffle` to your list of dependencies in `mix.exs`:

  ```elixir
  def deps do
    [
      {:photo_shuffle, "~> 0.2.0"}
    ]
  end
  ```

  ## Quick Start

  ```elixir
  # Process images from a directory
  {:ok, images} = PhotoShuffle.process_images("/path/to/images", "Gallery")

  # Shuffle and select 6 random images
  selected = PhotoShuffle.shuffle_images(images, 6)

  # Generate a title from a filename
  title = PhotoShuffle.generate_title("morning-market.jpg")
  # => "Morning Market"
  ```

  ## Configuration

  Both settings are optional:

  ```elixir
  # config/config.exs
  config :photo_shuffle,
    file_system: PhotoShuffle.FileSystem.Local,
    locations: ["Lisbon", "Porto", "Faro"]

  # config/test.exs
  config :photo_shuffle,
    file_system: PhotoShuffle.FileSystemMock
  ```

  If you configure `:locations`, each image is assigned one of them. The choice is stable but
  arbitrary: it says nothing about where a photo was taken. Without `:locations`, every
  image's location is `nil`. To attach real information, use the `:metadata` option of
  `process_images/3`.

  `:locations` is read at runtime. `:file_system` is read at compile time, so set it in
  `config/config.exs` or an environment file it imports, not in `config/runtime.exs`. To
  choose a file system at runtime, pass the `:file_system` option to `process_images/3`.
  """

  alias PhotoShuffle.Image

  @file_system Application.compile_env(
                 :photo_shuffle,
                 :file_system,
                 PhotoShuffle.FileSystem.Local
               )

  @default_title "Untitled"

  @doc """
  Processes images from a directory and returns a list of Image structs.

  Scans the given directory for image files, generates metadata for each,
  and returns a list of Image structs ready for display.

  ## Parameters

    * `path` - The directory path to scan for images
    * `category` - The category to assign to all images (e.g., "Landscapes", "Desserts")
    * `opts` - Optional keyword list:
      * `:base_url` - Base URL for image src (default: "/images")
      * `:url_builder` - Custom function to build image URLs `(path, base_url -> url)`
      * `:recursive` - Whether to include images in subdirectories (default: `false`)
      * `:default_title` - Title for images whose filename describes nothing
        (default: `"Untitled"`)
      * `:metadata` - Function that receives each image's path relative to `path` and
        returns a map to store in the image's `:metadata` field (default: an empty map)
      * `:file_system` - Module implementing `PhotoShuffle.FileSystemBehaviour`
        (default: the configured `:file_system`)

  By default, `src` is the base URL followed by the image's path relative to `path`, with
  each path segment percent-encoded. When you scan several directories separately, give
  each its own `:base_url` so that files with the same name get different URLs.

  The location also depends only on the path relative to `path`, so it does not change
  when the application is deployed to a different directory.

  ## Returns

    * `{:ok, [%Image{}]}` - List of Image structs
    * `{:error, reason}` - Error tuple if a directory cannot be read. The reason is
      `:recursive_not_supported` if `:recursive` is set and the file system module does
      not implement `list_images/2`

  ## Examples

  ```elixir
  PhotoShuffle.process_images("/app/priv/static/images/travel", "Travel",
    base_url: "/images/travel"
  )
  # => {:ok, [
  #      %PhotoShuffle.Image{
  #        src: "/images/travel/old-harbour.jpg",
  #        title: "Old Harbour",
  #        category: "Travel",
  #        location: nil,
  #        metadata: %{},
  #        original_path: "/app/priv/static/images/travel/old-harbour.jpg"
  #      }
  #    ]}

  # With a custom URL builder
  url_builder = fn path, _base_url ->
    "/" <> (path |> String.split("priv/static/") |> List.last())
  end

  PhotoShuffle.process_images("/app/priv/static/images", "Gallery", url_builder: url_builder)

  # With metadata defined by your application
  prices = %{"mug.jpg" => 12, "bowl.jpg" => 18}

  PhotoShuffle.process_images("/app/priv/static/images", "Ceramics",
    metadata: fn relative_path -> %{price: prices[relative_path]} end
  )
  ```

  """
  @spec process_images(String.t(), String.t(), keyword()) ::
          {:ok, [Image.t()]} | {:error, term()}
  def process_images(path, category, opts \\ []) do
    base_url = Keyword.get(opts, :base_url, "/images")
    file_system = Keyword.get(opts, :file_system, @file_system)
    metadata_fun = Keyword.get(opts, :metadata, fn _relative_path -> %{} end)

    with {:ok, image_paths} <- list_images(file_system, path, opts) do
      images =
        Enum.map(image_paths, fn image_path ->
          relative_path = relative_path(image_path, path)

          src =
            case Keyword.fetch(opts, :url_builder) do
              {:ok, url_builder} -> url_builder.(image_path, base_url)
              :error -> build_image_url(relative_path, base_url)
            end

          title = image_path |> file_system.basename() |> generate_title(opts)

          Image.new(src, title, category,
            location: smart_location(relative_path, category),
            metadata: metadata_fun.(relative_path),
            original_path: image_path
          )
        end)

      {:ok, images}
    end
  end

  @doc """
  Randomly shuffles a collection of images and selects N items.

  Uses a random sort to shuffle the images, then selects up to `count` items.
  If the collection has fewer than `count` items, returns all items shuffled.

  ## Parameters

    * `images` - List of Image structs to shuffle
    * `count` - Number of images to select (default: 6)

  ## Returns

    * List of shuffled Image structs, up to `count` items

  ## Examples

      iex> images = for n <- 1..3, do: PhotoShuffle.Image.new("/\#{n}.jpg", "Image", "Any")
      iex> selected = PhotoShuffle.shuffle_images(images, 2)
      iex> length(selected)
      2

      iex> PhotoShuffle.shuffle_images([], 6)
      []

  """
  @spec shuffle_images([Image.t()], non_neg_integer()) :: [Image.t()]
  def shuffle_images(images, count \\ 6)
  def shuffle_images([], _count), do: []

  def shuffle_images(images, count) when is_list(images) and is_integer(count) and count >= 0 do
    images
    |> Enum.shuffle()
    |> Enum.take(min(count, length(images)))
  end

  @doc """
  Generates a human-readable title from an image filename.

  Handles various naming conventions:
  - Descriptive filenames → Words separated by spaces, each starting with a capital.
    Other capitals are kept ("HVAC", "McDonald"), unless the whole name is uppercase
  - Camera filenames (such as IMG_XXXX or DSC_XXXX) → The default title
  - Filenames without any letters → The default title

  ## Parameters

    * `filename` - The image filename (with or without extension). Any directories
      are ignored
    * `opts` - Optional keyword list:
      * `:default_title` - Title to use when the filename describes nothing
        (default: `"Untitled"`)

  ## Returns

    * A human-readable title string

  ## Examples

      iex> PhotoShuffle.generate_title("morning-market.jpg")
      "Morning Market"

      iex> PhotoShuffle.generate_title("IMG_5366.jpg")
      "Untitled"

      iex> PhotoShuffle.generate_title("12345.png", default_title: "Gallery image")
      "Gallery image"

  """
  @spec generate_title(String.t(), keyword()) :: String.t()
  def generate_title(filename, opts \\ []) do
    name =
      filename
      |> Path.basename()
      |> Path.rootname()
      |> String.replace(~r/[_-]/, " ")
      |> String.trim()

    if descriptive?(name) do
      titleize(name)
    else
      Keyword.get(opts, :default_title, @default_title)
    end
  end

  @doc """
  Assigns one of the configured locations to an image, based on its path.

  Locations are optional labels chosen by your application. This picks one for variety;
  it does not detect where a photo was taken.

  Uses a hash function to consistently map image paths to locations.
  The same path always receives the same location, as long as the configured
  locations stay the same. Different paths can share a location.

  The whole path is hashed, so pass a path that does not vary between deployments.
  `process_images/3` uses the path relative to the scanned directory.

  ## Parameters

    * `path` - The image path (used for hashing)
    * `_category` - The image category (reserved for future use)

  ## Returns

    * A location string from the configured locations, or `nil` if there are none

  ## Examples

  With no configured locations:

      iex> PhotoShuffle.smart_location("old-harbour.jpg", "Travel")
      nil

  """
  @spec smart_location(String.t(), String.t()) :: String.t() | nil
  def smart_location(path, _category) do
    case locations() do
      [] -> nil
      locations -> Enum.at(locations, rem(hash_path(path), length(locations)))
    end
  end

  @doc """
  Returns the configured locations, or an empty list if there are none.

  Configure them via application config:

  ```elixir
  config :photo_shuffle, locations: ["Location 1", "Location 2"]
  ```

  ## Examples

      iex> PhotoShuffle.locations()
      []

  """
  @spec locations() :: [String.t()]
  def locations do
    Application.get_env(:photo_shuffle, :locations, [])
  end

  @doc """
  Creates a consistent hash from a string path.

  This is used internally for deterministic location mapping. The hash is the same on
  every machine and Erlang/OTP version. It is not cryptographic.

  ## Examples

      iex> PhotoShuffle.hash_path("travel/old-harbour.jpg")
      8_142_288

  """
  @spec hash_path(String.t()) :: non_neg_integer()
  def hash_path(path) when is_binary(path), do: :erlang.phash2(path)

  # Private Functions

  defp list_images(file_system, path, opts) do
    cond do
      !Keyword.get(opts, :recursive, false) ->
        file_system.list_images(path)

      Code.ensure_loaded?(file_system) and function_exported?(file_system, :list_images, 2) ->
        file_system.list_images(path, recursive: true)

      true ->
        {:error, :recursive_not_supported}
    end
  end

  # Falls back to the filename when a custom file system returns paths outside the root.
  defp relative_path(image_path, root) do
    root_segments = Path.split(root)
    {prefix, rest} = image_path |> Path.split() |> Enum.split(length(root_segments))

    if prefix == root_segments and rest != [] do
      Path.join(rest)
    else
      Path.basename(image_path)
    end
  end

  defp build_image_url(relative_path, base_url) do
    encoded_path =
      relative_path
      |> Path.split()
      |> Enum.map_join("/", &URI.encode(&1, fn char -> URI.char_unreserved?(char) end))

    Path.join(base_url, encoded_path)
  end

  defp descriptive?(name) do
    # Names that cameras and phones generate, e.g. IMG_5366, DSC0042, PXL_20240115_093000
    camera_name = ~r/^(?:IMG|MVIMG|PXL|DSC|DSCN|DSCF|DCIM|GOPR|PICT|SAM)\s*E?\d[\d\s()]*$/i

    String.match?(name, ~r/\p{L}/u) and not String.match?(name, camera_name)
  end

  defp titleize(name) do
    # An all-uppercase name says nothing about which words are acronyms.
    name = if name == String.upcase(name), do: String.downcase(name), else: name

    name
    |> String.split()
    |> Enum.map_join(" ", fn word ->
      {first, rest} = String.split_at(word, 1)
      String.upcase(first) <> rest
    end)
  end
end
