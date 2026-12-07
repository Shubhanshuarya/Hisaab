/// Built-in categories and the merchants that map to them.
const uncategorized = 'Uncategorized';

const categories = <String>[
  'Food',
  'Groceries',
  'Travel',
  'Shopping',
  'Bills',
  'Subscriptions',
  'Fuel',
  'Health',
  'Rent',
  'Family',
  'Friends',
  'Investments',
  'Cash',
  'Other',
  uncategorized,
];

const _merchantWords = <String, List<String>>{
  'Travel': ['uber', 'ola', 'rapido', 'irctc', 'metro', 'redbus', 'makemytrip', 'indigo', 'fastag', 'yatra', 'namma yatri'],
  'Food': ['swiggy', 'zomato', 'canteen', 'cafe', 'restaurant', 'dominos', 'mcdonald', 'kfc', 'starbucks', 'chai', 'pizza', 'eatclub', 'bakery'],
  'Groceries': ['bigbasket', 'blinkit', 'zepto', 'dmart', 'instamart', 'jiomart', 'grofers', 'kirana', 'more retail', 'reliance fresh'],
  'Shopping': ['amazon', 'flipkart', 'myntra', 'ajio', 'meesho', 'nykaa', 'decathlon', 'croma', 'reliance digital'],
  'Bills': ['airtel', 'jio', 'vodafone', 'bses', 'electricity', 'bescom', 'tata power', 'act fibernet', 'broadband', 'gas', 'water', 'adani'],
  'Subscriptions': ['netflix', 'spotify', 'hotstar', 'prime video', 'youtube', 'apple', 'google play', 'sonyliv'],
  'Fuel': ['petrol', 'hpcl', 'iocl', 'bpcl', 'indian oil', 'shell', 'fuel'],
  'Health': ['apollo', 'pharmeasy', '1mg', 'netmeds', 'hospital', 'clinic', 'medical', 'pharmacy', 'practo'],
  'Investments': ['zerodha', 'groww', 'upstox', 'kuvera', 'mutual fund', 'sip'],
};

/// Guess a category from the payee name or UPI handle. Returns
/// [uncategorized] when nothing matches.
String guessCategory(String? name, String? vpa) {
  final hay = '${name ?? ''} ${vpa ?? ''}'.toLowerCase();
  if (hay.trim().isEmpty) return uncategorized;
  for (final e in _merchantWords.entries) {
    for (final w in e.value) {
      if (RegExp('(^|[^a-z])${RegExp.escape(w)}').hasMatch(hay)) return e.key;
    }
  }
  return uncategorized;
}

/// Nice display name for a known merchant handle such as "uber.india@axisbank".
String? knownMerchantName(String? name, String? vpa) {
  final hay = '${name ?? ''} ${vpa ?? ''}'.toLowerCase();
  const names = {
    'uber': 'Uber', 'ola': 'Ola', 'rapido': 'Rapido', 'swiggy': 'Swiggy', 'zomato': 'Zomato',
    'amazon': 'Amazon', 'flipkart': 'Flipkart', 'blinkit': 'Blinkit', 'zepto': 'Zepto',
    'bigbasket': 'BigBasket', 'airtel': 'Airtel', 'jio': 'Jio', 'netflix': 'Netflix',
    'irctc': 'IRCTC', 'myntra': 'Myntra', 'cred': 'CRED',
  };
  for (final e in names.entries) {
    if (RegExp('(^|[^a-z])${e.key}([^a-z]|\$)').hasMatch(hay)) return e.value;
  }
  return null;
}
