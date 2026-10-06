import '../models/app_user.dart';
import '../models/owner_profile.dart';
import '../models/product.dart';
import '../models/review.dart';
import '../models/shop_order.dart';
import '../models/shop_profile.dart';

// Sample data matching the Figma screens. Times are relative to "now" so the
// countdown labels and the sales chart always look realistic.

/// Kamal Perera is the shop owner persona from Milestone 01.
OwnerProfile demoOwner(String userId) {
  return OwnerProfile(
    id: userId,
    fullName: 'Kamal Perera',
    email: 'kamalperera@gmail.com',
    phoneNumber: '071 234 5678',
  );
}

ShopProfile demoShop(String shopId) {
  return ShopProfile(
    id: shopId,
    name: 'Green Mart',
    address: '42 Temple Road, Nugegoda',
    addressNote: 'Front dispatch counter · Curbside rack',
    phone: '+94 11 281 9400',
    mobile: '077 458 1290',
  );
}

const OrderItem _sambaRice2kg =
    OrderItem(name: 'Samba Rice', quantity: 2, unit: 'kg', unitPrice: 245);
const OrderItem _sambaRice1kg =
    OrderItem(name: 'Samba Rice', quantity: 1, unit: 'kg', unitPrice: 245);
const OrderItem _milk =
    OrderItem(name: 'Fresh Milk', quantity: 1, unit: 'L', unitPrice: 450);
const OrderItem _bread = OrderItem(
  name: 'Sandwich Bread',
  quantity: 1,
  unit: 'loaf',
  unitPrice: 180,
);
const OrderItem _eggs = OrderItem(
  name: 'Brown Eggs (10 pk)',
  quantity: 1,
  unit: 'Pack',
  unitPrice: 355,
);
const OrderItem _tea = OrderItem(
  name: 'Ceylon Black Tea 200g',
  quantity: 1,
  unit: 'Pack',
  unitPrice: 470,
);
const OrderItem _onions =
    OrderItem(name: 'Red Onions', quantity: 1, unit: 'kg', unitPrice: 320);
const OrderItem _dhal =
    OrderItem(name: 'Mysore Dhal', quantity: 1, unit: 'kg', unitPrice: 390);
const OrderItem _oil = OrderItem(
  name: 'Coconut Oil',
  quantity: 1,
  unit: 'Bottle',
  unitPrice: 780,
);
const OrderItem _sugar =
    OrderItem(name: 'White Sugar', quantity: 1, unit: 'kg', unitPrice: 275);

double _sum(List<OrderItem> items) {
  return items.fold<double>(0, (total, item) => total + item.lineTotal);
}

List<ShopOrder> demoOrders(String shopId) {
  final now = DateTime.now();
  DateTime inMinutes(int minutes) => now.add(Duration(minutes: minutes));

  ShopOrder order({
    required String number,
    required String customerId,
    required String name,
    required String phone,
    required OrderStatus status,
    required DateTime pickup,
    required DateTime created,
    required List<OrderItem> items,
    String payment = 'Pay on Counter Pickup',
    List<int> packed = const <int>[],
    DateTime? completedAt,
  }) {
    return ShopOrder(
      id: 'demo_$number',
      orderNumber: number,
      shopId: shopId,
      customerId: customerId,
      customerName: name,
      customerPhone: phone,
      status: status,
      pickupTime: pickup,
      createdAt: created,
      items: items,
      total: _sum(items),
      paymentMethod: payment,
      packedIndexes: packed,
      completedAt: completedAt,
    );
  }

  final active = <ShopOrder>[
    order(
      number: 'LM1024',
      customerId: 'demo_customer_1',
      name: 'Sanduni Perera',
      phone: '077-458-1290',
      status: OrderStatus.newOrder,
      pickup: inMinutes(35),
      created: inMinutes(-70),
      items: const [_sambaRice2kg, _milk, _bread, _eggs],
    ),
    order(
      number: 'LM1025',
      customerId: 'demo_customer_2',
      name: 'Ruwan Silva',
      phone: '071-220-4518',
      status: OrderStatus.newOrder,
      pickup: inMinutes(65),
      created: inMinutes(-40),
      items: const [_milk, _tea],
      payment: 'Paid Online',
    ),
    order(
      number: 'LM1021',
      customerId: 'demo_customer_3',
      name: 'K. Perera',
      phone: '076-901-3344',
      status: OrderStatus.preparing,
      pickup: inMinutes(10),
      created: inMinutes(-95),
      items: const [_onions, _dhal, _oil, _sugar, _tea],
      packed: const [0, 1, 2],
    ),
    order(
      number: 'LM1019',
      customerId: 'demo_customer_4',
      name: 'Nimasha Perera',
      phone: '070-345-8821',
      status: OrderStatus.ready,
      pickup: inMinutes(20),
      created: inMinutes(-120),
      items: const [_sambaRice1kg, _milk],
      packed: const [0, 1],
    ),
  ];

  // Completed orders spread over the last 7 days, for the sales summary.
  const baskets = <List<OrderItem>>[
    [_sambaRice2kg, _eggs],
    [_milk, _bread, _tea],
    [_oil, _dhal],
    [_sambaRice1kg, _sugar, _onions],
    [_eggs, _milk],
    [_tea, _bread],
    [_oil, _sambaRice2kg, _milk],
  ];
  const customers = <String>[
    'Dilani Fernando',
    'Amal Jayasuriya',
    'Tharushi Bandara',
    'Nuwan Wickramasinghe',
  ];
  const ordersPerDay = <int>[2, 3, 1, 2, 3, 2, 1];

  final completed = <ShopOrder>[];
  var counter = 0;
  for (var daysAgo = 0; daysAgo < ordersPerDay.length; daysAgo++) {
    for (var n = 0; n < ordersPerDay[daysAgo]; n++) {
      final done = now.subtract(
        Duration(days: daysAgo, hours: 1 + n, minutes: 10 * n),
      );
      final items = baskets[counter % baskets.length];
      completed.add(
        order(
          number: 'LM${1000 - counter}',
          customerId: 'demo_customer_${5 + counter % customers.length}',
          name: customers[counter % customers.length],
          phone: '077-112-90${10 + counter}',
          status: OrderStatus.completed,
          pickup: done,
          created: done.subtract(const Duration(hours: 2)),
          items: items,
          payment: counter.isEven ? 'Pay on Counter Pickup' : 'Paid Online',
          packed: [for (var i = 0; i < items.length; i++) i],
          completedAt: done,
        ),
      );
      counter++;
    }
  }

  return [...active, ...completed];
}

List<Product> demoProducts(String shopId) {
  Product product(
    String id,
    String name,
    String category,
    String unit,
    double price,
    int stock, {
    int threshold = 10,
    String code = '',
    String barcode = '',
  }) {
    return Product(
      // The shop id is part of the product id, so two shops that both load
      // the sample products never overwrite each other.
      id: '${shopId}_$id',
      shopId: shopId,
      name: name,
      category: category,
      unit: unit,
      price: price,
      stock: stock,
      lowStockThreshold: threshold,
      code: code,
      barcode: barcode,
    );
  }

  return [
    product(
      'keeri_samba_5kg',
      'Keeri Samba Rice 5kg',
      'Rice & Grains',
      'Pack',
      1450,
      2,
      code: '88210',
      barcode: '79214051',
    ),
    product(
      'white_bread',
      'Traditional White Bread 450g',
      'Bakery',
      'Pcs',
      160,
      0,
      threshold: 5,
      code: '88304',
    ),
    product('samba_rice', 'Samba Rice', 'Rice & Grains', 'kg', 245, 45,
        code: '88201'),
    product('fresh_milk', 'Fresh Milk', 'Dairy & Eggs', 'L', 450, 24,
        code: '88120'),
    product('sandwich_bread', 'Sandwich Bread', 'Bakery', 'Pcs', 180, 12,
        threshold: 5, code: '88301'),
    product('brown_eggs', 'Brown Eggs (10 pk)', 'Dairy & Eggs', 'Pack', 355, 30,
        code: '88125'),
    product('black_tea', 'Ceylon Black Tea 200g', 'Beverages', 'Pack', 470, 18,
        code: '88410'),
    product('red_onions', 'Red Onions', 'Produce', 'kg', 320, 26,
        code: '88502'),
    product('mysore_dhal', 'Mysore Dhal', 'Rice & Grains', 'kg', 390, 34,
        code: '88205'),
    product('coconut_oil', 'Coconut Oil', 'Household', 'Bottle', 780, 15,
        threshold: 5, code: '88611'),
    product('white_sugar', 'White Sugar', 'Rice & Grains', 'kg', 275, 40,
        code: '88208'),
  ];
}

// ---------------------------------------------------------------------------
// Demo marketplace: several shops and a customer, used while Firebase is not
// connected. Each shop has its own owner account, products and orders.
// ---------------------------------------------------------------------------

/// Password of every built-in demo account.
const String kDemoPassword = 'demo1234';

/// The demo customer is Nimasha Perera, the customer persona from
/// Milestone 01. Order LM1019 in [demoOrders] already belongs to her.
const String kDemoCustomerId = 'demo_customer_4';

/// The first demo shop (Green Mart, owned by Kamal Perera).
const String kDemoShopId = 'demo_shop';

/// One built-in account. Shop owners also come with their shop.
class DemoAccount {
  const DemoAccount({required this.user, this.shop});

  final AppUser user;
  final ShopProfile? shop;
}

List<DemoAccount> demoAccounts() {
  return [
    const DemoAccount(
      user: AppUser(
        id: kDemoCustomerId,
        role: UserRole.customer,
        fullName: 'Nimasha Perera',
        email: 'nimasha@gmail.com',
        phoneNumber: '070 345 8821',
      ),
    ),
    DemoAccount(
      user: const AppUser(
        id: kDemoShopId,
        role: UserRole.shopOwner,
        fullName: 'Kamal Perera',
        email: 'kamalperera@gmail.com',
        phoneNumber: '071 234 5678',
      ),
      shop: demoShop(kDemoShopId),
    ),
    const DemoAccount(
      user: AppUser(
        id: 'demo_shop_2',
        role: UserRole.shopOwner,
        fullName: 'Sunil Jayawardena',
        email: 'sunil@familystores.lk',
        phoneNumber: '077 610 2245',
      ),
      shop: ShopProfile(
        id: 'demo_shop_2',
        name: 'Family Stores',
        address: '118 High Level Road, Maharagama',
        addressNote: 'Counter next to the entrance',
        phone: '+94 11 285 0031',
        mobile: '077 610 2245',
        weekdayOpen: 420,
        weekdayClose: 1260,
        sundayClosed: true,
        slotMinutes: 30,
        maxOrdersPerSlot: 4,
      ),
    ),
    const DemoAccount(
      user: AppUser(
        id: 'demo_shop_3',
        role: UserRole.shopOwner,
        fullName: 'Fathima Rizvi',
        email: 'fathima@cityfresh.lk',
        phoneNumber: '076 455 9087',
      ),
      shop: ShopProfile(
        id: 'demo_shop_3',
        name: 'City Fresh Grocery',
        address: '9 Station Road, Dehiwala',
        addressNote: 'Pickup shelf beside the cashier',
        phone: '+94 11 271 6654',
        mobile: '076 455 9087',
        weekdayOpen: 540,
        weekdayClose: 1320,
        sundayOpen: 540,
        sundayClose: 1080,
        slotMinutes: 60,
        maxOrdersPerSlot: 6,
      ),
    ),
  ];
}

/// Products of every demo shop. Some items are sold by more than one shop
/// at different prices, like in real neighbourhood shops.
List<Product> demoMarketProducts() {
  Product item(
    String shopId,
    String id,
    String name,
    String category,
    String unit,
    double price,
    int stock, {
    int threshold = 10,
    bool available = true,
  }) {
    return Product(
      id: '${shopId}_$id',
      shopId: shopId,
      name: name,
      category: category,
      unit: unit,
      price: price,
      stock: stock,
      lowStockThreshold: threshold,
      isAvailable: available,
    );
  }

  const family = 'demo_shop_2';
  const city = 'demo_shop_3';

  return [
    ...demoProducts(kDemoShopId),
    item(family, 'nadu_rice_5kg', 'Nadu Rice 5kg', 'Rice & Grains', 'Pack',
        1480, 22),
    item(family, 'red_rice', 'Red Raw Rice', 'Rice & Grains', 'kg', 230, 60),
    item(family, 'fresh_milk', 'Fresh Milk', 'Dairy & Eggs', 'L', 440, 16),
    item(family, 'curd', 'Buffalo Curd 1L', 'Dairy & Eggs', 'Pcs', 620, 8,
        threshold: 5),
    item(family, 'roast_paan', 'Roast Paan', 'Bakery', 'Pcs', 120, 30),
    item(family, 'carrot', 'Carrot', 'Produce', 'kg', 400, 18),
    item(family, 'beans', 'Green Beans', 'Produce', 'kg', 750, 9),
    item(family, 'tomato', 'Tomato', 'Produce', 'kg', 300, 25),
    item(family, 'pumpkin', 'Pumpkin', 'Produce', 'kg', 180, 14),
    item(family, 'cream_soda', 'Cream Soda 1.5L', 'Beverages', 'Bottle', 380,
        40),
    item(family, 'cracker', 'Cream Cracker 190g', 'Snacks', 'Pack', 260, 0),
    item(family, 'soap', 'Laundry Soap Bar', 'Household', 'Pcs', 140, 50),
    item(city, 'basmati', 'Basmati Rice', 'Rice & Grains', 'kg', 690, 35),
    item(city, 'brown_eggs', 'Brown Eggs (10 pk)', 'Dairy & Eggs', 'Pack', 365,
        20),
    item(city, 'cheese', 'Cheddar Cheese 200g', 'Dairy & Eggs', 'Pack', 1150,
        6, threshold: 4),
    item(city, 'whole_wheat', 'Whole Wheat Bread', 'Bakery', 'Pcs', 240, 10,
        threshold: 4),
    item(city, 'pineapple', 'Pineapple', 'Produce', 'Pcs', 350, 12),
    item(city, 'avocado', 'Avocado', 'Produce', 'kg', 700, 7),
    item(city, 'broccoli', 'Fresh Broccoli', 'Produce', 'kg', 950, 5,
        threshold: 5),
    item(city, 'red_onions', 'Red Onions', 'Produce', 'kg', 310, 40),
    item(city, 'orange_juice', 'Orange Juice 1L', 'Beverages', 'Bottle', 890,
        15),
    item(city, 'black_tea', 'Ceylon Black Tea 200g', 'Beverages', 'Pack', 455,
        28),
    item(city, 'chips', 'Cassava Chips 100g', 'Snacks', 'Pack', 220, 45),
    item(city, 'dish_wash', 'Dish Wash Liquid 500ml', 'Household', 'Bottle',
        420, 18),
  ];
}

/// A few reviews so the Reviews screen is not empty in the demo.
List<Review> demoReviews() {
  final now = DateTime.now();
  Review review(
    int n,
    String shopId,
    String name,
    int rating,
    String comment,
    int daysAgo,
  ) {
    final when = now.subtract(Duration(days: daysAgo, hours: n));
    return Review(
      id: 'demo_review_$n',
      shopId: shopId,
      orderId: 'demo_review_order_$n',
      userId: 'demo_reviewer_$n',
      userName: name,
      rating: rating,
      comment: comment,
      createdAt: when,
      updatedAt: when,
    );
  }

  return [
    review(1, kDemoShopId, 'Dilani Fernando', 5,
        'Order was packed and waiting when I arrived. No queue at all.', 1),
    review(2, kDemoShopId, 'Amal Jayasuriya', 4,
        'Quick pickup. One item was swapped for a bigger pack, but they '
        'called first.', 3),
    review(3, kDemoShopId, 'Tharushi Bandara', 5, '', 6),
    review(4, 'demo_shop_2', 'Nuwan Wickramasinghe', 4,
        'Fresh vegetables and the stock shown in the app was correct.', 2),
    review(5, 'demo_shop_3', 'Ishara Gunawardena', 3,
        'Good prices. Had to wait about five minutes at the counter.', 4),
  ];
}
