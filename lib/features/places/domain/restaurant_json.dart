import 'place.dart';

/// A restaurant as the API sends it (place and owner reads both use it).
PlaceRestaurant restaurantFromJson(Map<String, dynamic> r) => PlaceRestaurant(
  id: r['id'] as String,
  name: r['name'] as String,
  category: r['category'] as String,
  subcategory: r['subcategory'] as String?,
  cuisine: r['cuisine'] as String?,
  halalClaim: r['halalClaim'] as String?,
  halalQuote: r['halalQuote'] as String?,
  halalSourceUrl: r['halalSourceUrl'] as String?,
  cover: r['cover'] as String?,
  halalBrand: switch (r['halalBrand']) {
    final Map<String, dynamic> b => (
      outlets: (b['outlets'] as num).toInt(),
      url: b['url'] as String,
    ),
    _ => null,
  },
);
