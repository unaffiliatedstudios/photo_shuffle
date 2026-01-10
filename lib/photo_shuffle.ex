defmodule PhotoShuffle do
  @moduledoc """
  A lightweight library for managing and shuffling image collections with intelligent metadata generation.

  PhotoShuffle provides functionality for:
  - Processing images from directories
  - Randomly selecting images from collections
  - Generating smart titles from filenames
  - Extracting location data from EXIF metadata (GPS coordinates, location tags)
  - Assigning deterministic fallback locations via hashing
  - Managing image metadata

  Perfect for portfolio sites, galleries, and any application that needs randomized image displays.

  ## Installation

  Add `photo_shuffle` to your list of dependencies in `mix.exs`:

  ```elixir
  def deps do
    [
      {:photo_shuffle, "~> 0.1.0"}
    ]
  end
  ```

  ## Quick Start

  ```elixir
  # Process images from a directory
  {:ok, images} = PhotoShuffle.process_images("/path/to/images", "Windows")

  # Shuffle and select 6 random images
  selected = PhotoShuffle.shuffle_images(images, 6)

  # Generate a title from a filename
  title = PhotoShuffle.generate_title("IMG_5366.jpg")
  # => "Professional Installation Project"

  # Get deterministic location for an image
  location = PhotoShuffle.smart_location("/path/to/IMG_5366.jpg", "Windows")
  # => "Denver"
  ```

  ## Configuration

  Configure the file system implementation and locations in your config:

  ```elixir
  # config/config.exs
  config :photo_shuffle,
    file_system: PhotoShuffle.FileSystem.Local,
    locations: ["Denver", "Aurora", "Boulder", "Fort Collins"]

  # config/test.exs
  config :photo_shuffle,
    file_system: PhotoShuffle.FileSystemMock
  ```

  If no locations are configured, PhotoShuffle uses a default set of Colorado locations.

  ## API Design Philosophy

  This library uses a pragmatic approach to return values:
  - `process_images/3` returns `{:ok, list} | {:error, reason}` because file I/O can fail
  - `shuffle_images/2`, `generate_title/1`, and `smart_location/2` return bare values
    because they operate on in-memory data and cannot fail (they will raise on invalid input)
  - This avoids unnecessary error tuple wrapping for operations that are guaranteed to succeed
    with valid inputs
  """

  alias PhotoShuffle.Image
  alias PhotoShuffle.Metadata

  require Logger

  @file_system Application.compile_env(
                 :photo_shuffle,
                 :file_system,
                 PhotoShuffle.FileSystem.Local
               )

  # Default Colorado locations (can be overridden in config)
  @default_locations [
    "Denver",
    "Aurora",
    "Boulder",
    "Fort Collins",
    "Colorado Springs",
    "Adams County",
    "Arvada",
    "Broomfield",
    "Lakewood",
    "Westminster",
    "Thornton",
    "Centennial",
    "Longmont",
    "Cheyenne"
  ]

  @doc """
  Processes images from a directory and returns a list of Image structs.

  Scans the given directory for image files, generates metadata for each,
  and returns a list of Image structs ready for display.

  ## Parameters

    * `path` - The directory path to scan for images
    * `category` - The category to assign to all images (e.g., "Windows", "Exterior")
    * `opts` - Optional keyword list:
      * `:base_url` - Base URL for image src (default: "/images")
      * `:url_builder` - Custom function to build image URLs `(path, base_url -> url)`

  ## Returns

    * `{:ok, [%Image{}]}` - List of Image structs
    * `{:error, reason}` - Error tuple if directory cannot be read

  ## Examples

      iex> PhotoShuffle.process_images("/priv/static/images/windows", "Windows")
      {:ok, [
        %PhotoShuffle.Image{
          src: "/images/windows/IMG_5366.jpg",
          title: "Professional Installation Project",
          category: "Windows",
          location: "Denver",
          original_path: "/priv/static/images/windows/IMG_5366.jpg"
        },
        # ...
      ]}

      # With custom URL builder
      iex> url_builder = fn path, _base ->
      ...>   "/" <> String.split(path, "priv/static/") |> List.last()
      ...> end
      iex> PhotoShuffle.process_images("/path", "Windows", url_builder: url_builder)

  """
  @spec process_images(String.t(), String.t(), keyword()) ::
          {:ok, [Image.t()]} | {:error, term()}
  def process_images(path, category, opts \\ []) do
    base_url = Keyword.get(opts, :base_url, "/images")
    url_builder = Keyword.get(opts, :url_builder, &build_image_url/2)

    case @file_system.list_images(path) do
      {:ok, image_paths} ->
        images =
          image_paths
          |> Enum.map(fn image_path ->
            filename = @file_system.basename(image_path)
            title = generate_title(filename)
            location = smart_location(image_path, category)

            # Build the web-accessible URL
            src = url_builder.(image_path, base_url)

            Image.new(src, title, category,
              location: location,
              original_path: image_path
            )
          end)

        {:ok, images}

      {:error, reason} ->
        {:error, reason}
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

      iex> images = [%PhotoShuffle.Image{}, %PhotoShuffle.Image{}, %PhotoShuffle.Image{}]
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

  Converts filenames like "IMG_5366.jpg" or "window-installation-denver.jpg"
  into readable titles. Handles various naming conventions:
  - IMG_XXXX patterns → "Professional Installation Project"
  - Descriptive filenames → Titlecased words
  - Numeric filenames → "Project Showcase"

  ## Parameters

    * `filename` - The image filename (with or without extension)

  ## Returns

    * A human-readable title string

  ## Examples

      iex> PhotoShuffle.generate_title("IMG_5366.jpg")
      "Professional Installation Project"

      iex> PhotoShuffle.generate_title("beautiful-door-entry.jpg")
      "Beautiful Door Entry"

      iex> PhotoShuffle.generate_title("12345.png")
      "Project Showcase"

  """
  @spec generate_title(String.t()) :: String.t()
  def generate_title(filename) do
    name =
      filename
      |> Path.rootname()
      |> String.replace(~r/[_-]/, " ")
      |> String.trim()

    cond do
      # IMG_XXXX pattern
      String.match?(name, ~r/^IMG\s+\d+$/i) ->
        "Professional Installation Project"

      # Purely numeric
      String.match?(name, ~r/^\d+$/) ->
        "Project Showcase"

      # Descriptive filename
      String.length(name) > 0 ->
        name
        |> String.split()
        |> Enum.map(&String.capitalize/1)
        |> Enum.join(" ")

      # Fallback
      true ->
        "Portfolio Project"
    end
  end

  @doc """
  Assigns a location to an image using EXIF metadata or deterministic hashing.

  This function attempts to extract location information from the image's EXIF metadata
  (GPS coordinates or location tags). If no EXIF location data is available, it falls
  back to using a hash function to consistently map image paths to locations.

  The fallback ensures the same image path always receives the same location,
  providing consistency across page loads.

  ## Parameters

    * `path` - The image file path (used for EXIF reading and hashing)
    * `_category` - The image category (reserved for future use)

  ## Returns

    * A location string from EXIF metadata or the configured locations list

  ## Examples

      # With EXIF GPS data
      iex> PhotoShuffle.smart_location("/path/to/photo_with_gps.jpg", "Windows")
      "39.7392°N, 104.9903°W"  # Extracted from EXIF

      # Without EXIF data - deterministic fallback
      iex> PhotoShuffle.smart_location("/path/to/IMG_5366.jpg", "Windows")
      "Denver"  # Always returns the same location for this path

      iex> PhotoShuffle.smart_location("/path/to/IMG_8427.jpg", "Windows")
      "Boulder"  # Different path, different location

  """
  @spec smart_location(String.t(), String.t()) :: String.t()
  def smart_location(path, _category) do
    # Try to extract location from EXIF metadata first
    case Metadata.extract_location(path) do
      {:ok, location} ->
        Logger.debug("Found EXIF location for #{path}: #{location}")
        location

      {:error, reason} ->
        Logger.debug("No EXIF location for #{path} (#{reason}), using fallback")
        fallback_location(path)
    end
  end

  # Fallback to hash-based deterministic location
  defp fallback_location(path) do
    locs = locations()

    if length(locs) == 0 do
      raise ArgumentError,
            "PhotoShuffle locations list cannot be empty. " <>
              "Please configure at least one location in your config.exs"
    end

    # Hash the path to get a deterministic index
    hash = hash_path(path)
    index = rem(hash, length(locs))

    Enum.at(locs, index)
  end

  @doc """
  Returns the list of all available locations.

  Locations can be configured via application config:

  ```elixir
  config :photo_shuffle, locations: ["Location 1", "Location 2"]
  ```

  ## Examples

      iex> PhotoShuffle.locations()
      ["Denver", "Aurora", "Boulder", ...]

  """
  @spec locations() :: [String.t()]
  def locations do
    Application.get_env(:photo_shuffle, :locations, @default_locations)
  end

  @doc """
  Creates a simple but consistent hash from a string path.

  This is used internally for deterministic location mapping.

  ## Examples

      iex> PhotoShuffle.hash_path("/path/to/image.jpg")
      1847  # Deterministic hash value

  """
  @spec hash_path(String.t()) :: non_neg_integer()
  def hash_path(path) do
    path
    |> String.to_charlist()
    |> Enum.reduce(0, fn char, acc -> acc + char end)
    |> abs()
  end

  # Private Functions

  defp build_image_url(image_path, base_url) do
    # Simple default: base_url + filename
    filename = Path.basename(image_path)
    Path.join(base_url, filename)
  end
end
