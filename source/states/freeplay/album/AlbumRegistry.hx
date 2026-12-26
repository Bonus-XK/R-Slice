package states.freeplay.album;

import states.freeplay.album.AlbumData;


class AlbumRegistry extends RsliceRegistry
{

  public static final instance:AlbumRegistry = new AlbumRegistry();

  public function new()
  {
    super('ui/freeplay/albums');
  }

  public function fetchEntry(albumId:Null<String>):Album {
    var data = readJson(albumId);
    if(data == null) return null; //? "null" means 'no album'
    var album_data = new AlbumData();
    album_data.mergeWithJson(data);
    return new Album(albumId,album_data);
  }
}
