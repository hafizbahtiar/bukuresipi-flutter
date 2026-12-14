import '../../domain/owner.dart';

/// The transition from the owner's taped list photo into a restaurant's cover.
class OwnerPlacePhotoFlight {
  const OwnerPlacePhotoFlight({required this.name, required this.cover});

  final String name;
  final String cover;
}

Object ownerPlacePhotoTag(String placeId) => 'owner-place-photo-$placeId';

/// The branch row and the actual cover currently painted on the parent route.
class OwnerBranchPreview {
  const OwnerBranchPreview({required this.branch, required this.placeCover});

  final OwnerPlace branch;
  final String? placeCover;

  bool get sharesCover =>
      placeCover != null &&
      (branch.cover == null || branch.cover == placeCover);
}
