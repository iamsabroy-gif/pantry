/// Product categories offered when importing or adding an item.
const List<String> kCategories = [
  'dairy',
  'vegetable',
  'fruit',
  'egg',
  'staple',
  'bakery',
  'other',
  kHouseholdCategory,
];

/// Non-food goods (detergent, soap, tissues, ...): kept in the pantry so they
/// can be re-ordered, but they never expire.
const String kHouseholdCategory = 'household';

/// Shelf life stored for items that never expire.
const int kNoExpiryShelfLifeDays = 3650;

/// Shelf life used when an item leaves the household category.
const int kDefaultShelfLifeDays = 7;

/// Whether items in [category] never expire: no use-soon warnings, no
/// reminders, and left out of the used/wasted totals.
bool isNeverExpiring(String category) => category == kHouseholdCategory;

/// Shelf life to store when an item moves from [from] to [to].
int shelfLifeForCategoryChange(String from, String to, int current) {
  if (isNeverExpiring(to)) return kNoExpiryShelfLifeDays;
  if (isNeverExpiring(from)) return kDefaultShelfLifeDays;
  return current;
}
