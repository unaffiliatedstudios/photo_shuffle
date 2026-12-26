# PhotoShuffle

[![Hex.pm](https://img.shields.io/hexpm/v/photo_shuffle.svg)](https://hex.pm/packages/photo_shuffle)
[![Documentation](https://img.shields.io/badge/hex-docs-lightgreen.svg)](https://hexdocs.pm/photo_shuffle/)
[![License](https://img.shields.io/hexpm/l/photo_shuffle.svg)](https://github.com/unaffiliatedstudios/photo_shuffle/blob/main/LICENSE)

A lightweight Elixir library that prepares collections of images for presentation. It finds image files, generates titles and URLs, attaches metadata your application defines, and shuffles the result.

It suits any image collection: photography galleries, product catalogs, property listings, menus, travel sites, event albums or portfolios. Your application decides what an image represents. PhotoShuffle does not read or change image contents.

## Features

- 🎲 **Random Shuffling** - Intelligently shuffle and select N images from collections
- 📝 **Smart Titles** - Automatically generate human-readable titles from filenames
- 🏷️ **Your Own Metadata** - Attach any data to each image with a function
- 📍 **Optional Locations** - Stable assignment from a list you provide
- 🔌 **Pluggable File Systems** - Behaviour-based design for easy mocking and testing
- ⚡ **Zero Runtime Dependencies** - Lightweight with no external runtime deps
- 📚 **Comprehensive Documentation** - Full ExDoc coverage with examples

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

# Camera filenames describe nothing, so they get a default title
PhotoShuffle.generate_title("IMG_5366.jpg")
# => "Untitled"
PhotoShuffle.generate_title("IMG_5366.jpg", default_title: "Gallery image")
# => "Gallery image"
```

## Usage in Phoenix LiveView

```elixir
defmodule MyAppWeb.GalleryLive do
  use MyAppWeb, :live_view

  def mount(_params, _session, socket) do
    # Load and shuffle images
    path = Application.app_dir(:my_app, "priv/static/images/gallery")
    {:ok, all_images} = PhotoShuffle.process_images(path, "Gallery", base_url: "/images/gallery")
    displayed_images = PhotoShuffle.shuffle_images(all_images, 8)
    
    {:ok, assign(socket, images: displayed_images, all_images: all_images)}
  end

  def handle_event("refresh_gallery", _params, socket) do
    # Shuffle again on button click
    new_images = PhotoShuffle.shuffle_images(socket.assigns.all_images, 8)
    {:noreply, assign(socket, images: new_images)}
  end

  def render(assigns) do
    ~H"""
    <div class="grid grid-cols-3 gap-4">
      <%= for image <- @images do %>
        <div class="relative">
          <img src={image.src} alt={image.title} />
          <p>{image.title}</p>
        </div>
      <% end %>
    </div>
    <button phx-click="refresh_gallery">Shuffle Gallery</button>
    """
  end
end
```

## Configuration

```elixir
# config/config.exs
config :photo_shuffle,
  file_system: PhotoShuffle.FileSystem.Local,
  locations: ["Lisbon", "Porto", "Faro"]

# config/test.exs  
config :photo_shuffle,
  file_system: MyApp.PhotoShuffleFilesystemMock
```

Both settings are optional. If you configure `:locations`, each image is assigned one of them. The
choice is stable but arbitrary: it says nothing about where a photo was taken. Without
`:locations`, every image's location is `nil`.

`:locations` is read at runtime. `:file_system` is
read at compile time, so it has no effect in `config/runtime.exs`. To choose a file system at
runtime, pass the `:file_system` option to `process_images/3`.

## Metadata

Use `:metadata` to attach whatever your application knows about an image. The function receives
the image's path relative to the scanned directory, and its result is stored in `image.metadata`:

```elixir
prices = %{"mug.jpg" => 12, "bowl.jpg" => 18}

{:ok, images} =
  PhotoShuffle.process_images("/path/to/products", "Ceramics",
    metadata: fn relative_path -> %{price: prices[relative_path]} end
  )
```

### Using EXIF data

PhotoShuffle does not read image contents, but you can combine `:metadata` with an EXIF library.
This example uses [`erlang_exif`](https://hex.pm/packages/erlang_exif), which reads JPEG files. Add
it to your own dependencies:

```elixir
{:erlang_exif, "~> 3.1"}
```

Then add a module that picks the values you need:

```elixir
defmodule MyApp.PhotoExif do
  def read(path) do
    case :erlang_exif.read(path, :maps) do
      {:ok, exif} -> %{taken_at: exif[:date_time_original], coordinates: coordinates(exif)}
      {:error, _reason} -> %{taken_at: nil, coordinates: nil}
    end
  end

  defp coordinates(%{
         gps_latitude: latitude,
         gps_latitude_ref: latitude_ref,
         gps_longitude: longitude,
         gps_longitude_ref: longitude_ref
       }) do
    with {:ok, latitude} <- decimal(latitude, latitude_ref),
         {:ok, longitude} <- decimal(longitude, longitude_ref) do
      {latitude, longitude}
    end
  end

  defp coordinates(_exif), do: nil

  # Converts degrees, minutes and seconds. South and west are negative.
  defp decimal([{:ratio, d, dd}, {:ratio, m, md}, {:ratio, s, sd}], <<ref, _rest::binary>>)
       when dd > 0 and md > 0 and sd > 0 do
    degrees = d / dd + m / md / 60 + s / sd / 3600
    {:ok, Float.round(if(ref in [?S, ?W], do: -degrees, else: degrees), 6)}
  end

  defp decimal(_dms, _ref), do: nil
end
```

The `:metadata` function receives a relative path, so join it to the scanned directory:

```elixir
dir = "/path/to/images"

{:ok, images} =
  PhotoShuffle.process_images(dir, "Travel",
    metadata: fn relative_path -> MyApp.PhotoExif.read(Path.join(dir, relative_path)) end
  )

# image.metadata
# => %{taken_at: "2026:06:01 10:00:00", coordinates: {39.7392, -104.9903}}
```

Images without EXIF data get `nil` values.

> **Privacy:** GPS coordinates can reveal where someone lives. Leave `coordinates` out unless you need
> them, and check before showing them publicly. `PhotoShuffle.Image.to_map/1` includes metadata, so
> they also end up in any JSON you build from it. Not displaying coordinates does not remove them
> from the image files you serve.

## Subdirectories

Only the given directory is scanned by default. Pass `recursive: true` to include its
subdirectories, which are kept in the image URLs:

```elixir
{:ok, images} = PhotoShuffle.process_images("/app/priv/static/images", "Gallery", recursive: true)
# /app/priv/static/images/coast/sunset.jpg => "/images/coast/sunset.jpg"
```

If you scan directories separately, give each its own `:base_url`.

## Custom URL Builder

Default URLs are percent-encoded. A custom builder's result is used as is.

For custom path transformations:

```elixir
# Custom URL builder that strips "priv/static/" prefix
url_builder = fn path, _base_url ->
  case String.split(path, "priv/static/", parts: 2) do
    [_prefix, relative] -> "/" <> relative
    _ -> "/" <> Path.basename(path)
  end
end

{:ok, images} = PhotoShuffle.process_images(
  "/app/priv/static/images",  
  "Gallery",
  url_builder: url_builder
)
```

## Testing with Mox

```elixir
# test/test_helper.exs
Mox.defmock(MyApp.FileSystemMock, for: PhotoShuffle.FileSystemBehaviour)

# test/my_module_test.exs
test "processes images" do
  Mox.expect(MyApp.FileSystemMock, :list_images, fn _path ->
    {:ok, ["/path/img1.jpg", "/path/img2.jpg"]}
  end)

  Mox.expect(MyApp.FileSystemMock, :basename, 2, fn path ->
    Path.basename(path)
  end)

  {:ok, images} = MyModule.load_images()
  assert length(images) == 2
end
```

## API Documentation

### Core Functions

- `PhotoShuffle.process_images/3` - Load and process images from a directory
- `PhotoShuffle.shuffle_images/2` - Randomly shuffle and select N images
- `PhotoShuffle.generate_title/2` - Generate human-readable titles
- `PhotoShuffle.smart_location/2` - Assign one of your configured locations
- `PhotoShuffle.hash_path/1` - Create consistent hashes for paths

See [HexDocs](https://hexdocs.pm/photo_shuffle) for full API documentation.

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Run tests (`mix test`)
4. Run code quality checks (`mix credo`, `mix dialyzer`)
5. Commit your changes (`git commit -m 'Add amazing feature'`)
6. Push to the branch (`git push origin feature/amazing-feature`)
7. Open a Pull Request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for version history.
