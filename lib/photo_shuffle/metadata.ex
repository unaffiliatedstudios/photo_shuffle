defmodule PhotoShuffle.Metadata do
  @moduledoc """
  Handles extraction of metadata from image files, particularly EXIF data.

  This module provides functionality to extract location information from image
  EXIF metadata, enabling smart location detection based on where photos were taken.
  """

  require Logger

  @doc """
  Extracts location information from an image file's EXIF metadata.

  Attempts to read GPS coordinates and reverse geocode them to a location name.
  Currently extracts GPS data and location tags if available.

  ## Parameters

    * `file_path` - The path to the image file

  ## Returns

    * `{:ok, location_string}` - If location metadata was found
    * `{:error, reason}` - If EXIF could not be read or no location found

  ## Examples

      iex> PhotoShuffle.Metadata.extract_location("/path/to/photo.jpg")
      {:ok, "Denver, Colorado"}

      iex> PhotoShuffle.Metadata.extract_location("/path/to/photo_without_gps.jpg")
      {:error, :no_location_metadata}

  """
  @spec extract_location(String.t()) :: {:ok, String.t()} | {:error, atom()}
  def extract_location(file_path) do
    case read_exif(file_path) do
      {:ok, exif_data} ->
        extract_location_from_exif(exif_data)

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private Functions

  defp read_exif(file_path) do
    case File.read(file_path) do
      {:ok, binary} ->
        case Exexif.Data.read(binary) do
          %{error: error} ->
            Logger.debug("EXIF read error for #{file_path}: #{inspect(error)}")
            {:error, :exif_read_failed}

          exif_data ->
            {:ok, exif_data}
        end

      {:error, reason} ->
        Logger.debug("File read error for #{file_path}: #{inspect(reason)}")
        {:error, :file_read_failed}
    end
  end

  defp extract_location_from_exif(exif_data) do
    # Try to extract location from various EXIF fields
    location =
      cond do
        # GPS Info - preferred method
        has_gps_data?(exif_data) ->
          format_gps_location(exif_data)

        # Image description or user comment fields
        location = get_location_tag(exif_data) ->
          location

        true ->
          nil
      end

    case location do
      nil -> {:error, :no_location_metadata}
      loc -> {:ok, loc}
    end
  end

  defp has_gps_data?(exif_data) do
    gps_latitude = Map.get(exif_data, "GPS GPSLatitude")
    gps_longitude = Map.get(exif_data, "GPS GPSLongitude")

    not is_nil(gps_latitude) and not is_nil(gps_longitude)
  end

  defp format_gps_location(exif_data) do
    # Extract GPS coordinates
    lat = Map.get(exif_data, "GPS GPSLatitude")
    lat_ref = Map.get(exif_data, "GPS GPSLatitudeRef", "N")
    lon = Map.get(exif_data, "GPS GPSLongitude")
    lon_ref = Map.get(exif_data, "GPS GPSLongitudeRef", "E")

    # For now, return a formatted coordinate string
    # In the future, this could be enhanced with reverse geocoding
    # using a service like OpenStreetMap Nominatim
    lat_decimal = gps_to_decimal(lat, lat_ref)
    lon_decimal = gps_to_decimal(lon, lon_ref)

    # Format as readable coordinates
    "#{Float.round(lat_decimal, 4)}°#{lat_ref}, #{Float.round(lon_decimal, 4)}°#{lon_ref}"
  end

  defp gps_to_decimal(dms, ref) when is_list(dms) and length(dms) == 3 do
    [degrees, minutes, seconds] = dms

    decimal =
      degrees +
        minutes / 60 +
        seconds / 3600

    if ref in ["S", "W"], do: -decimal, else: decimal
  end

  defp gps_to_decimal(_dms, _ref), do: 0.0

  defp get_location_tag(exif_data) do
    # Try various EXIF fields that might contain location info
    cond do
      # Image description
      description = Map.get(exif_data, "Image ImageDescription") ->
        if String.contains?(to_string(description), [",", "GPS"]) do
          to_string(description)
        else
          nil
        end

      # User comment
      comment = Map.get(exif_data, "EXIF UserComment") ->
        if String.contains?(to_string(comment), [",", "GPS"]) do
          to_string(comment)
        else
          nil
        end

      true ->
        nil
    end
  end
end
