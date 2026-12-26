defmodule PhotoShuffle.Image do
  @moduledoc """
  Represents an image with its metadata.

  This struct holds all information about an image: its path, title and
  category, plus optional metadata.

  ## Fields

    * `:src` - The path or URL to the image file
    * `:title` - A human-readable title for the image
    * `:category` - The category this image belongs to (e.g., "Landscapes", "Desserts")
    * `:location` - An optional location label, or `nil`
    * `:metadata` - A map of anything else your application needs (default: `%{}`)
    * `:original_path` - The original filesystem path to the image
  """

  @enforce_keys [:src, :title, :category]
  defstruct [
    :src,
    :title,
    :category,
    :location,
    :original_path,
    metadata: %{}
  ]

  @type t :: %__MODULE__{
          src: String.t(),
          title: String.t(),
          category: String.t(),
          location: String.t() | nil,
          original_path: String.t() | nil,
          metadata: map()
        }

  @doc """
  Creates a new Image struct.

  ## Examples

      iex> PhotoShuffle.Image.new(
      ...>   "/images/travel/old-harbour.jpg",
      ...>   "Old Harbour",
      ...>   "Travel"
      ...> )
      %PhotoShuffle.Image{
        src: "/images/travel/old-harbour.jpg",
        title: "Old Harbour",
        category: "Travel",
        location: nil,
        original_path: nil,
        metadata: %{}
      }

  """
  @spec new(String.t(), String.t(), String.t(), keyword()) :: t()
  def new(src, title, category, opts \\ []) do
    %__MODULE__{
      src: src,
      title: title,
      category: category,
      location: Keyword.get(opts, :location),
      original_path: Keyword.get(opts, :original_path),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Converts an Image struct to a map suitable for JSON encoding.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = image) do
    %{
      src: image.src,
      title: image.title,
      category: image.category,
      location: image.location,
      original_path: image.original_path,
      metadata: image.metadata
    }
  end
end
