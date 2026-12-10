/// The transition from the owner's taped list photo into a restaurant's cover.
class OwnerPlacePhotoFlight {
  const OwnerPlacePhotoFlight({required this.name, required this.cover});

  final String name;
  final String cover;
}

Object ownerPlacePhotoTag(String placeId) => 'owner-place-photo-$placeId';
