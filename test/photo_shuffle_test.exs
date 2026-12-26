defmodule PhotoShuffleTest do
  # Not async: some tests change the :locations application env.
  use ExUnit.Case, async: false

  alias PhotoShuffle.Image

  # Tests tagged `:quirk` record behaviour that is questionable but deliberately
  # left alone. List them with: mix test --only quirk --trace

  doctest PhotoShuffle

  defmodule MinimalFileSystem do
    # Implements only the callbacks that existed in 0.1.0.
    @behaviour PhotoShuffle.FileSystemBehaviour

    @impl true
    def list_images(_path), do: {:ok, ["/elsewhere/front-door.jpg"]}

    @impl true
    def file_exists?(_path), do: true

    @impl true
    def basename(path), do: Path.basename(path)
  end

  defp put_locations(locations) do
    previous = Application.fetch_env(:photo_shuffle, :locations)

    on_exit(fn ->
      case previous do
        {:ok, value} -> Application.put_env(:photo_shuffle, :locations, value)
        :error -> Application.delete_env(:photo_shuffle, :locations)
      end
    end)

    Application.put_env(:photo_shuffle, :locations, locations)
  end

  defp touch(dir, name) do
    path = Path.join(dir, name)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, "")
    path
  end

  defp images(count) do
    for n <- 1..count, do: Image.new("/images/#{n}.jpg", "Image #{n}", "Test")
  end

  describe "process_images/3" do
    @describetag :tmp_dir

    test "builds an image struct for each file, in path order", %{tmp_dir: dir} do
      put_locations(["Denver"])
      window = touch(dir, "window-install.png")
      door = touch(dir, "front_door.jpg")
      touch(dir, "notes.txt")

      assert PhotoShuffle.process_images(dir, "Exterior") ==
               {:ok,
                [
                  %Image{
                    src: "/images/front_door.jpg",
                    title: "Front Door",
                    category: "Exterior",
                    location: "Denver",
                    original_path: door
                  },
                  %Image{
                    src: "/images/window-install.png",
                    title: "Window Install",
                    category: "Exterior",
                    location: "Denver",
                    original_path: window
                  }
                ]}
    end

    test "assigns the location smart_location/2 gives for the relative path", %{tmp_dir: dir} do
      put_locations(~w(A B C D E F G))
      touch(dir, "door.jpg")

      assert {:ok, [image]} = PhotoShuffle.process_images(dir, "Doors")
      assert is_binary(image.location)
      assert image.location == PhotoShuffle.smart_location("door.jpg", "Doors")
    end

    test "gives the same locations wherever the directory is deployed", %{tmp_dir: dir} do
      put_locations(~w(A B C D E F G))

      locations =
        for release <- ~w(release-1 release-2) do
          root = Path.join(dir, release)
          for n <- 1..20, do: touch(root, "photos/#{n}.jpg")
          {:ok, images} = PhotoShuffle.process_images(root <> "/", "Any", recursive: true)
          Enum.map(images, & &1.location)
        end

      assert [same, same] = locations
      assert length(same) == 20
      assert length(Enum.uniq(same)) > 1
    end

    test "leaves locations nil by default", %{tmp_dir: dir} do
      touch(dir, "door.jpg")

      assert {:ok, [%Image{location: nil}]} = PhotoShuffle.process_images(dir, "Doors")
    end

    test "stores what :metadata returns for the relative path", %{tmp_dir: dir} do
      touch(dir, "mugs/blue.jpg")
      opts = [recursive: true, metadata: fn path -> %{sku: path} end]

      assert {:ok, [%Image{metadata: %{sku: "mugs/blue.jpg"}}]} =
               PhotoShuffle.process_images(dir, "Any", opts)

      assert {:ok, [%Image{metadata: metadata}]} =
               PhotoShuffle.process_images(dir, "Any", recursive: true)

      assert metadata == %{}
    end

    test "uses :default_title for filenames that describe nothing", %{tmp_dir: dir} do
      touch(dir, "IMG_5366.jpg")

      assert {:ok, [%Image{title: "Untitled"}]} = PhotoShuffle.process_images(dir, "Any")

      assert {:ok, [%Image{title: "Our Work"}]} =
               PhotoShuffle.process_images(dir, "Any", default_title: "Our Work")
    end

    test "returns an empty list for an empty directory", %{tmp_dir: dir} do
      assert PhotoShuffle.process_images(dir, "Any") == {:ok, []}
    end

    test "returns an error for a missing directory", %{tmp_dir: dir} do
      assert PhotoShuffle.process_images(Path.join(dir, "missing"), "Any") == {:error, :enoent}
    end

    test "honours :base_url, with or without a trailing slash", %{tmp_dir: dir} do
      touch(dir, "door.jpg")

      for base <- ["https://cdn.example.com/gallery", "https://cdn.example.com/gallery/"] do
        assert {:ok, [image]} = PhotoShuffle.process_images(dir, "Any", base_url: base)
        assert image.src == "https://cdn.example.com/gallery/door.jpg"
      end
    end

    test "passes the full path and base URL to :url_builder", %{tmp_dir: dir} do
      path = touch(dir, "door.jpg")
      builder = fn image_path, base_url -> "#{base_url}|#{image_path}" end

      assert {:ok, [image]} =
               PhotoShuffle.process_images(dir, "Any", base_url: "/base", url_builder: builder)

      assert image.src == "/base|#{path}"
    end

    test "does not descend into subdirectories by default", %{tmp_dir: dir} do
      touch(dir, "top.jpg")
      touch(dir, "nested/inner.jpg")

      assert {:ok, [%Image{src: "/images/top.jpg"}]} = PhotoShuffle.process_images(dir, "Any")
    end

    test "with :recursive, keeps subdirectories in URLs", %{tmp_dir: dir} do
      touch(dir, "windows/a.jpg")
      touch(dir, "doors/a.jpg")
      touch(dir, "top.jpg")

      assert {:ok, images} = PhotoShuffle.process_images(dir, "Any", recursive: true)

      assert Enum.map(images, & &1.src) ==
               ["/images/doors/a.jpg", "/images/top.jpg", "/images/windows/a.jpg"]
    end

    test "handles relative directories", %{tmp_dir: dir} do
      touch(dir, "doors/a.jpg")
      relative = Path.relative_to_cwd(dir)

      for root <- [relative, "./" <> relative, "../#{Path.basename(File.cwd!())}/#{relative}"] do
        assert {:ok, [image]} = PhotoShuffle.process_images(root, "Any", recursive: true)
        assert image.src == "/images/doors/a.jpg"
      end
    end

    test "percent-encodes default URLs", %{tmp_dir: dir} do
      touch(dir, "our work/front door #1?.jpg")

      assert {:ok, [image]} = PhotoShuffle.process_images(dir, "Any", recursive: true)
      assert image.src == "/images/our%20work/front%20door%20%231%3F.jpg"
    end

    test "supports file systems written for 0.1.0", %{tmp_dir: dir} do
      opts = [file_system: MinimalFileSystem]

      assert {:ok, [%Image{src: "/images/front-door.jpg", title: "Front Door"}]} =
               PhotoShuffle.process_images(dir, "Any", opts)

      assert PhotoShuffle.process_images(dir, "Any", [recursive: true] ++ opts) ==
               {:error, :recursive_not_supported}
    end
  end

  describe "shuffle_images/2" do
    test "returns the requested number of distinct images from the input" do
      input = images(10)
      selected = PhotoShuffle.shuffle_images(input, 4)

      assert length(selected) == 4
      assert Enum.uniq(selected) == selected
      assert selected -- input == []
    end

    test "defaults to six images" do
      assert length(PhotoShuffle.shuffle_images(images(10))) == 6
    end

    test "returns every image when count exceeds the collection" do
      input = images(3)
      assert Enum.sort(PhotoShuffle.shuffle_images(input, 10)) == Enum.sort(input)
    end

    test "handles an empty collection and a zero count" do
      assert PhotoShuffle.shuffle_images([], 6) == []
      assert PhotoShuffle.shuffle_images(images(3), 0) == []
    end

    test "changes the order, and is reproducible by seeding :rand" do
      input = images(50)

      :rand.seed(:exsss, {1, 2, 3})
      first = PhotoShuffle.shuffle_images(input, 50)
      second = PhotoShuffle.shuffle_images(input, 50)
      :rand.seed(:exsss, {1, 2, 3})
      replay = PhotoShuffle.shuffle_images(input, 50)

      assert first != input
      assert second != first
      assert replay == first
    end

    @tag :quirk
    test "rejects an invalid count only when the collection is non-empty" do
      # Kept in a variable so the compiler does not flag the deliberate misuse.
      count = String.to_integer("-1")

      assert PhotoShuffle.shuffle_images([], count) == []

      assert_raise FunctionClauseError, fn ->
        PhotoShuffle.shuffle_images(images(1), count)
      end
    end
  end

  describe "generate_title/1" do
    test "title-cases words separated by hyphens, underscores or spaces" do
      assert PhotoShuffle.generate_title("beautiful-door-entry.jpg") == "Beautiful Door Entry"
      assert PhotoShuffle.generate_title("front_door.jpg") == "Front Door"
      assert PhotoShuffle.generate_title("__front--door  view_.jpg") == "Front Door View"
    end

    test "accepts a filename without an extension" do
      assert PhotoShuffle.generate_title("front-door") == "Front Door"
    end

    test "keeps numbers that accompany words" do
      assert PhotoShuffle.generate_title("kitchen-2.jpg") == "Kitchen 2"
    end

    test "handles non-ASCII words" do
      assert PhotoShuffle.generate_title("élan-café.jpg") == "Élan Café"
    end

    test "uses the default title for filenames that describe nothing" do
      for name <- ~w(IMG_5366.jpg img-5366.jpg IMG5366.jpg IMG_E5366.HEIC DSC_0042.jpg
                     _DSC0042.jpg PXL_20240115_093000123.jpg IMG_20240115_093000.jpg
                     12345.png 2024-01-15.jpg ___.jpg) ++ ["IMG_5366 (1).jpg", ""] do
        assert {name, PhotoShuffle.generate_title(name)} == {name, "Untitled"}
      end

      assert PhotoShuffle.generate_title("IMG_5366.jpg", default_title: "Our Work") == "Our Work"
    end

    test "keeps words that only resemble camera names" do
      assert PhotoShuffle.generate_title("sample-3.jpg") == "Sample 3"
      assert PhotoShuffle.generate_title("IMG_5366_front_door.jpg") == "IMG 5366 Front Door"
    end

    test "keeps acronyms and interior capitals" do
      assert PhotoShuffle.generate_title("HVAC-McDonald.jpg") == "HVAC McDonald"
    end

    test "title-cases names that are entirely uppercase" do
      assert PhotoShuffle.generate_title("FRONT_DOOR.JPG") == "Front Door"
    end

    test "ignores directories" do
      assert PhotoShuffle.generate_title("doors/front-door.jpg") == "Front Door"
    end
  end

  describe "smart_location/2" do
    test "always gives the same configured location for the same path" do
      put_locations(~w(A B C D E F G))
      location = PhotoShuffle.smart_location("/path/to/a.jpg", "Windows")

      assert location in PhotoShuffle.locations()
      assert PhotoShuffle.smart_location("/path/to/a.jpg", "Windows") == location
    end

    test "ignores the category" do
      put_locations(~w(A B C D E F G))

      assert PhotoShuffle.smart_location("/a.jpg", "Windows") ==
               PhotoShuffle.smart_location("/a.jpg", "Doors")
    end

    test "uses locations configured at runtime" do
      put_locations(["Only Town"])
      assert PhotoShuffle.smart_location("/a.jpg", "Windows") == "Only Town"
    end

    test "returns nil when no locations are configured" do
      put_locations([])
      assert PhotoShuffle.smart_location("/a.jpg", "Windows") == nil
    end

    test "spreads sequential filenames evenly over the locations" do
      put_locations(Enum.to_list(1..14))

      counts =
        1..1400
        |> Enum.map(&PhotoShuffle.smart_location("IMG_#{&1}.jpg", "Any"))
        |> Enum.frequencies()

      # 100 each would be perfectly even.
      assert map_size(counts) == 14
      assert Enum.all?(Map.values(counts), &(&1 in 60..140))
    end
  end

  describe "locations/0" do
    test "is empty by default" do
      assert PhotoShuffle.locations() == []
    end

    test "returns the configured list" do
      put_locations(["A", "B"])
      assert PhotoShuffle.locations() == ["A", "B"]
    end
  end

  describe "hash_path/1" do
    test "is deterministic and non-negative" do
      assert PhotoShuffle.hash_path("/a.jpg") == PhotoShuffle.hash_path("/a.jpg")
      assert PhotoShuffle.hash_path("/a.jpg") >= 0
    end

    test "depends on the order of characters" do
      refute PhotoShuffle.hash_path("IMG_12.jpg") == PhotoShuffle.hash_path("IMG_21.jpg")
    end
  end
end
