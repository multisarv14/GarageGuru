// Domain records for one workshop.
//
// Every record is stored in three places with the same field names: the local SQLite table
// (the offline copy the UI reads), the Firestore document `{garageId}_{id}` and the JSON backup.
// Keeping one `toMap()` per record is what stops those three from drifting apart.

int _now() => DateTime.now().millisecondsSinceEpoch;

int readInt(Map<String, Object?> m, String key, [int fallback = 0]) {
  final v = m[key];
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

double readDouble(Map<String, Object?> m, String key, [double fallback = 0.0]) {
  final v = m[key];
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

String readStr(Map<String, Object?> m, String key, [String fallback = '']) {
  final v = m[key];
  return v is String ? v : fallback;
}

/// SQLite has no boolean, so the local copy stores 0/1 while Firestore stores true/false.
bool readBool(Map<String, Object?> m, String key, [bool fallback = false]) {
  final v = m[key];
  if (v is bool) return v;
  if (v is num) return v != 0;
  return fallback;
}

class JobCard {
  final int id;

  /// Workshop-visible bill number, e.g. `SG1001`. Issued once, on creation, and never reused.
  final String invoiceNumber;
  final String customerName;
  final String customerPhone;
  final String vehicleName;
  final String vehiclePlate;
  final String symptoms;
  final String diagnosis;

  /// ESTIMATE, OPEN, COMPLETED, CLOSED
  final String status;

  /// Comma separated invoice lines, each `Name (qty) @ ₹price`.
  final String tasks;
  final String materials;
  final double serviceCharges;
  final double partsCharges;
  final double taxes;

  /// Flat rupee amount knocked off the bill; shown as its own deduction line on the invoice.
  final double discount;
  final double totalAmount;
  final String vehicleType;
  final String vehicleMake;
  final String vehicleModel;
  final String vehicleVariant;
  final String vehicleKm;
  final String vehicleFuel;

  /// Used when a walk-in gives no name — a serial the front desk can call them by.
  final String customerSerial;
  final String mechanicName;

  /// Epoch millis the customer was promised the vehicle back; 0 when none was given.
  final int expectedDelivery;
  final String customerRemarks;
  final int creationTime;

  JobCard({
    this.id = 0,
    this.invoiceNumber = '',
    required this.customerName,
    required this.customerPhone,
    required this.vehicleName,
    required this.vehiclePlate,
    required this.symptoms,
    this.diagnosis = '',
    this.status = 'OPEN',
    this.tasks = '',
    this.materials = '',
    this.serviceCharges = 0,
    this.partsCharges = 0,
    this.taxes = 0,
    this.discount = 0,
    this.totalAmount = 0,
    this.vehicleType = '',
    this.vehicleMake = '',
    this.vehicleModel = '',
    this.vehicleVariant = '',
    this.vehicleKm = '',
    this.vehicleFuel = '',
    this.customerSerial = '',
    this.mechanicName = '',
    this.expectedDelivery = 0,
    this.customerRemarks = '',
    int? creationTime,
  }) : creationTime = creationTime ?? _now();

  JobCard copyWith({
    int? id,
    String? invoiceNumber,
    String? customerName,
    String? customerPhone,
    String? vehicleName,
    String? vehiclePlate,
    String? symptoms,
    String? diagnosis,
    String? status,
    String? tasks,
    String? materials,
    double? serviceCharges,
    double? partsCharges,
    double? taxes,
    double? discount,
    double? totalAmount,
    String? vehicleType,
    String? vehicleMake,
    String? vehicleModel,
    String? vehicleVariant,
    String? vehicleKm,
    String? vehicleFuel,
    String? customerSerial,
    String? mechanicName,
    int? expectedDelivery,
    String? customerRemarks,
    int? creationTime,
  }) =>
      JobCard(
        id: id ?? this.id,
        invoiceNumber: invoiceNumber ?? this.invoiceNumber,
        customerName: customerName ?? this.customerName,
        customerPhone: customerPhone ?? this.customerPhone,
        vehicleName: vehicleName ?? this.vehicleName,
        vehiclePlate: vehiclePlate ?? this.vehiclePlate,
        symptoms: symptoms ?? this.symptoms,
        diagnosis: diagnosis ?? this.diagnosis,
        status: status ?? this.status,
        tasks: tasks ?? this.tasks,
        materials: materials ?? this.materials,
        serviceCharges: serviceCharges ?? this.serviceCharges,
        partsCharges: partsCharges ?? this.partsCharges,
        taxes: taxes ?? this.taxes,
        discount: discount ?? this.discount,
        totalAmount: totalAmount ?? this.totalAmount,
        vehicleType: vehicleType ?? this.vehicleType,
        vehicleMake: vehicleMake ?? this.vehicleMake,
        vehicleModel: vehicleModel ?? this.vehicleModel,
        vehicleVariant: vehicleVariant ?? this.vehicleVariant,
        vehicleKm: vehicleKm ?? this.vehicleKm,
        vehicleFuel: vehicleFuel ?? this.vehicleFuel,
        customerSerial: customerSerial ?? this.customerSerial,
        mechanicName: mechanicName ?? this.mechanicName,
        expectedDelivery: expectedDelivery ?? this.expectedDelivery,
        customerRemarks: customerRemarks ?? this.customerRemarks,
        creationTime: creationTime ?? this.creationTime,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'invoiceNumber': invoiceNumber,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'vehicleName': vehicleName,
        'vehiclePlate': vehiclePlate,
        'symptoms': symptoms,
        'diagnosis': diagnosis,
        'status': status,
        'tasks': tasks,
        'materials': materials,
        'serviceCharges': serviceCharges,
        'partsCharges': partsCharges,
        'taxes': taxes,
        'discount': discount,
        'totalAmount': totalAmount,
        'vehicleType': vehicleType,
        'vehicleMake': vehicleMake,
        'vehicleModel': vehicleModel,
        'vehicleVariant': vehicleVariant,
        'vehicleKm': vehicleKm,
        'vehicleFuel': vehicleFuel,
        'customerSerial': customerSerial,
        'mechanicName': mechanicName,
        'expectedDelivery': expectedDelivery,
        'customerRemarks': customerRemarks,
        'creationTime': creationTime,
      };

  factory JobCard.fromMap(Map<String, Object?> m) => JobCard(
        id: readInt(m, 'id'),
        invoiceNumber: readStr(m, 'invoiceNumber'),
        customerName: readStr(m, 'customerName'),
        customerPhone: readStr(m, 'customerPhone'),
        vehicleName: readStr(m, 'vehicleName'),
        vehiclePlate: readStr(m, 'vehiclePlate'),
        symptoms: readStr(m, 'symptoms'),
        diagnosis: readStr(m, 'diagnosis'),
        status: readStr(m, 'status', 'OPEN'),
        tasks: readStr(m, 'tasks'),
        materials: readStr(m, 'materials'),
        serviceCharges: readDouble(m, 'serviceCharges'),
        partsCharges: readDouble(m, 'partsCharges'),
        taxes: readDouble(m, 'taxes'),
        discount: readDouble(m, 'discount'),
        totalAmount: readDouble(m, 'totalAmount'),
        vehicleType: readStr(m, 'vehicleType'),
        vehicleMake: readStr(m, 'vehicleMake'),
        vehicleModel: readStr(m, 'vehicleModel'),
        vehicleVariant: readStr(m, 'vehicleVariant'),
        vehicleKm: readStr(m, 'vehicleKm'),
        vehicleFuel: readStr(m, 'vehicleFuel'),
        customerSerial: readStr(m, 'customerSerial'),
        mechanicName: readStr(m, 'mechanicName'),
        expectedDelivery: readInt(m, 'expectedDelivery'),
        customerRemarks: readStr(m, 'customerRemarks'),
        creationTime: readInt(m, 'creationTime', _now()),
      );
}

class CashItem {
  final int id;

  /// INCOME or EXPENSE
  final String type;
  final double amount;
  final String category;
  final String paymentMode;
  final String description;
  final int timestamp;

  CashItem({
    this.id = 0,
    required this.type,
    required this.amount,
    required this.category,
    required this.paymentMode,
    required this.description,
    int? timestamp,
  }) : timestamp = timestamp ?? _now();

  CashItem copyWith({int? id}) => CashItem(
        id: id ?? this.id,
        type: type,
        amount: amount,
        category: category,
        paymentMode: paymentMode,
        description: description,
        timestamp: timestamp,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'type': type,
        'amount': amount,
        'category': category,
        'paymentMode': paymentMode,
        'description': description,
        'timestamp': timestamp,
      };

  factory CashItem.fromMap(Map<String, Object?> m) => CashItem(
        id: readInt(m, 'id'),
        type: readStr(m, 'type', 'INCOME'),
        amount: readDouble(m, 'amount'),
        category: readStr(m, 'category', 'Other'),
        paymentMode: readStr(m, 'paymentMode', 'Cash'),
        description: readStr(m, 'description'),
        timestamp: readInt(m, 'timestamp', _now()),
      );
}

/// A catalogue line: a service the workshop offers, or a spare/lubricant it holds.
///
/// [stockType] decides which fields mean anything. A Service is labour — it has a charge and
/// nothing else. A Spare or Lube is real stock and uses all of them.
class InventoryItem {
  final int id;
  final String name;

  /// Service, Spare, Lube
  final String stockType;

  /// TWO_WHEELER / FOUR_WHEELER / BOTH — decides which workshops are offered this item.
  final String vehicleCategory;
  final String companyName;
  final String partCode;
  final int quantity;
  final String unit;
  final double purchasePrice;
  final int minStockAlert;

  /// Selling price per unit — and, for a Service, simply the service charge.
  final double unitPrice;

  const InventoryItem({
    this.id = 0,
    required this.name,
    this.stockType = 'Spare',
    this.vehicleCategory = 'BOTH',
    this.companyName = '',
    this.partCode = '',
    required this.quantity,
    this.unit = '',
    this.purchasePrice = 0,
    required this.minStockAlert,
    required this.unitPrice,
  });

  bool get isService => stockType.toLowerCase() == 'service';

  /// What the workshop makes per unit. Meaningless for a Service, which has no cost price.
  double get profitPerUnit => isService ? 0 : unitPrice - purchasePrice;

  /// Services are labour: they are never counted, never run out and never block a bill.
  bool get tracksStock => !isService;

  InventoryItem copyWith({
    int? id,
    String? name,
    String? stockType,
    String? vehicleCategory,
    String? companyName,
    String? partCode,
    int? quantity,
    String? unit,
    double? purchasePrice,
    int? minStockAlert,
    double? unitPrice,
  }) =>
      InventoryItem(
        id: id ?? this.id,
        name: name ?? this.name,
        stockType: stockType ?? this.stockType,
        vehicleCategory: vehicleCategory ?? this.vehicleCategory,
        companyName: companyName ?? this.companyName,
        partCode: partCode ?? this.partCode,
        quantity: quantity ?? this.quantity,
        unit: unit ?? this.unit,
        purchasePrice: purchasePrice ?? this.purchasePrice,
        minStockAlert: minStockAlert ?? this.minStockAlert,
        unitPrice: unitPrice ?? this.unitPrice,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'stockType': stockType,
        'vehicleCategory': vehicleCategory,
        'companyName': companyName,
        'partCode': partCode,
        'quantity': quantity,
        'unit': unit,
        'purchasePrice': purchasePrice,
        'minStockAlert': minStockAlert,
        'unitPrice': unitPrice,
      };

  factory InventoryItem.fromMap(Map<String, Object?> m) => InventoryItem(
        id: readInt(m, 'id'),
        name: readStr(m, 'name'),
        stockType: readStr(m, 'stockType', 'Spare'),
        vehicleCategory: readStr(m, 'vehicleCategory', 'BOTH'),
        companyName: readStr(m, 'companyName'),
        partCode: readStr(m, 'partCode'),
        quantity: readInt(m, 'quantity'),
        unit: readStr(m, 'unit'),
        purchasePrice: readDouble(m, 'purchasePrice'),
        minStockAlert: readInt(m, 'minStockAlert', 3),
        unitPrice: readDouble(m, 'unitPrice'),
      );
}

/// One withdrawal from the stock room — the audit trail explaining why a count dropped.
class StockIssue {
  final int id;
  final int inventoryItemId;
  final String itemName;
  final int quantity;
  final double unitPrice;
  final String issuedTo;

  /// Job card this stock went to, or 0 for a counter sale / internal use.
  final int jobCardId;
  final String reason;
  final int timestamp;

  StockIssue({
    this.id = 0,
    required this.inventoryItemId,
    required this.itemName,
    required this.quantity,
    this.unitPrice = 0,
    this.issuedTo = '',
    this.jobCardId = 0,
    this.reason = '',
    int? timestamp,
  }) : timestamp = timestamp ?? _now();

  double get totalValue => quantity * unitPrice;

  StockIssue copyWith({int? id}) => StockIssue(
        id: id ?? this.id,
        inventoryItemId: inventoryItemId,
        itemName: itemName,
        quantity: quantity,
        unitPrice: unitPrice,
        issuedTo: issuedTo,
        jobCardId: jobCardId,
        reason: reason,
        timestamp: timestamp,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'inventoryItemId': inventoryItemId,
        'itemName': itemName,
        'quantity': quantity,
        'unitPrice': unitPrice,
        'issuedTo': issuedTo,
        'jobCardId': jobCardId,
        'reason': reason,
        'timestamp': timestamp,
      };

  factory StockIssue.fromMap(Map<String, Object?> m) => StockIssue(
        id: readInt(m, 'id'),
        inventoryItemId: readInt(m, 'inventoryItemId'),
        itemName: readStr(m, 'itemName'),
        quantity: readInt(m, 'quantity'),
        unitPrice: readDouble(m, 'unitPrice'),
        issuedTo: readStr(m, 'issuedTo'),
        jobCardId: readInt(m, 'jobCardId'),
        reason: readStr(m, 'reason'),
        timestamp: readInt(m, 'timestamp', _now()),
      );
}

class ServiceMembership {
  final int id;
  final String customerName;
  final String customerPhone;
  final String membershipType;
  final int monthlyWashLimit;
  final int washesUsed;

  /// YYYY-MM-DD
  final String renewalDate;
  final double pendingBalance;

  const ServiceMembership({
    this.id = 0,
    required this.customerName,
    required this.customerPhone,
    required this.membershipType,
    this.monthlyWashLimit = 4,
    this.washesUsed = 0,
    required this.renewalDate,
    this.pendingBalance = 0,
  });

  ServiceMembership copyWith({int? id, int? washesUsed}) => ServiceMembership(
        id: id ?? this.id,
        customerName: customerName,
        customerPhone: customerPhone,
        membershipType: membershipType,
        monthlyWashLimit: monthlyWashLimit,
        washesUsed: washesUsed ?? this.washesUsed,
        renewalDate: renewalDate,
        pendingBalance: pendingBalance,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'membershipType': membershipType,
        'monthlyWashLimit': monthlyWashLimit,
        'washesUsed': washesUsed,
        'renewalDate': renewalDate,
        'pendingBalance': pendingBalance,
      };

  factory ServiceMembership.fromMap(Map<String, Object?> m) => ServiceMembership(
        id: readInt(m, 'id'),
        customerName: readStr(m, 'customerName'),
        customerPhone: readStr(m, 'customerPhone'),
        membershipType: readStr(m, 'membershipType'),
        monthlyWashLimit: readInt(m, 'monthlyWashLimit', 4),
        washesUsed: readInt(m, 'washesUsed'),
        renewalDate: readStr(m, 'renewalDate'),
        pendingBalance: readDouble(m, 'pendingBalance'),
      );
}

class CustomerProfile {
  final int id;

  /// Human-readable client code (CL-0001) minted when the profile is first saved.
  final String clientId;
  final String name;
  final String phone;
  final String email;
  final String vehicleName;
  final String vehiclePlate;
  final String address;
  final String notes;
  final int creationTime;

  CustomerProfile({
    this.id = 0,
    this.clientId = '',
    required this.name,
    required this.phone,
    this.email = '',
    this.vehicleName = '',
    this.vehiclePlate = '',
    this.address = '',
    this.notes = '',
    int? creationTime,
  }) : creationTime = creationTime ?? _now();

  CustomerProfile copyWith({int? id, String? clientId}) => CustomerProfile(
        id: id ?? this.id,
        clientId: clientId ?? this.clientId,
        name: name,
        phone: phone,
        email: email,
        vehicleName: vehicleName,
        vehiclePlate: vehiclePlate,
        address: address,
        notes: notes,
        creationTime: creationTime,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'clientId': clientId,
        'name': name,
        'phone': phone,
        'email': email,
        'vehicleName': vehicleName,
        'vehiclePlate': vehiclePlate,
        'address': address,
        'notes': notes,
        'creationTime': creationTime,
      };

  factory CustomerProfile.fromMap(Map<String, Object?> m) => CustomerProfile(
        id: readInt(m, 'id'),
        clientId: readStr(m, 'clientId'),
        name: readStr(m, 'name'),
        phone: readStr(m, 'phone'),
        email: readStr(m, 'email'),
        vehicleName: readStr(m, 'vehicleName'),
        vehiclePlate: readStr(m, 'vehiclePlate'),
        address: readStr(m, 'address'),
        notes: readStr(m, 'notes'),
        creationTime: readInt(m, 'creationTime', _now()),
      );
}

/// A group of users. Teams carry no permissions of their own — those come from the role.
class Team {
  final int id;
  final String name;
  final String description;
  final bool isActive;
  final int creationTime;

  Team({this.id = 0, required this.name, this.description = '', this.isActive = true, int? creationTime})
      : creationTime = creationTime ?? _now();

  Team copyWith({int? id, String? name, String? description, bool? isActive}) => Team(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description ?? this.description,
        isActive: isActive ?? this.isActive,
        creationTime: creationTime,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'description': description,
        'isActive': isActive,
        'creationTime': creationTime,
      };

  factory Team.fromMap(Map<String, Object?> m) => Team(
        id: readInt(m, 'id'),
        name: readStr(m, 'name'),
        description: readStr(m, 'description'),
        isActive: readBool(m, 'isActive', true),
        creationTime: readInt(m, 'creationTime', _now()),
      );
}

/// A named set of module permissions; [permissionsJson] is an encoded PermissionSet.
class Role {
  final int id;
  final String name;
  final String description;
  final String permissionsJson;

  /// The owner's own role cannot be edited away, or a garage could lock itself out.
  final bool isSystem;
  final int creationTime;

  Role({
    this.id = 0,
    required this.name,
    this.description = '',
    this.permissionsJson = '',
    this.isSystem = false,
    int? creationTime,
  }) : creationTime = creationTime ?? _now();

  Role copyWith({int? id, String? name, String? description, String? permissionsJson}) => Role(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description ?? this.description,
        permissionsJson: permissionsJson ?? this.permissionsJson,
        isSystem: isSystem,
        creationTime: creationTime,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'description': description,
        'permissionsJson': permissionsJson,
        'isSystem': isSystem,
        'creationTime': creationTime,
      };

  factory Role.fromMap(Map<String, Object?> m) => Role(
        id: readInt(m, 'id'),
        name: readStr(m, 'name'),
        description: readStr(m, 'description'),
        permissionsJson: readStr(m, 'permissionsJson'),
        isSystem: readBool(m, 'isSystem'),
        creationTime: readInt(m, 'creationTime', _now()),
      );
}

class TeamMember {
  final int id;
  final String name;

  /// Role name, kept for display and for older rows; [roleId] is what actually grants access.
  final String role;

  /// The mobile number is the login id — there is no separate username.
  final String phone;
  final String password;
  final bool isOwner;
  final int teamId;
  final int roleId;

  /// Users are never deleted, only deactivated, so history keeps pointing at a real person.
  final bool isActive;

  /// Firebase Auth uid, once the user has a login of their own.
  final String authUid;
  final String email;
  final int creationTime;

  TeamMember({
    this.id = 0,
    required this.name,
    required this.role,
    required this.phone,
    this.password = '',
    this.isOwner = false,
    this.teamId = 0,
    this.roleId = 0,
    this.isActive = true,
    this.authUid = '',
    this.email = '',
    int? creationTime,
  }) : creationTime = creationTime ?? _now();

  TeamMember copyWith({
    int? id,
    String? name,
    String? role,
    String? phone,
    int? teamId,
    int? roleId,
    bool? isActive,
  }) =>
      TeamMember(
        id: id ?? this.id,
        name: name ?? this.name,
        role: role ?? this.role,
        phone: phone ?? this.phone,
        password: password,
        isOwner: isOwner,
        teamId: teamId ?? this.teamId,
        roleId: roleId ?? this.roleId,
        isActive: isActive ?? this.isActive,
        authUid: authUid,
        email: email,
        creationTime: creationTime,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'role': role,
        'phone': phone,
        'password': password,
        'isOwner': isOwner,
        'teamId': teamId,
        'roleId': roleId,
        'isActive': isActive,
        'authUid': authUid,
        'email': email,
        'creationTime': creationTime,
      };

  factory TeamMember.fromMap(Map<String, Object?> m) => TeamMember(
        id: readInt(m, 'id'),
        name: readStr(m, 'name'),
        role: readStr(m, 'role', 'Technician'),
        phone: readStr(m, 'phone'),
        password: readStr(m, 'password'),
        isOwner: readBool(m, 'isOwner'),
        teamId: readInt(m, 'teamId'),
        roleId: readInt(m, 'roleId'),
        isActive: readBool(m, 'isActive', true),
        authUid: readStr(m, 'authUid'),
        email: readStr(m, 'email'),
        creationTime: readInt(m, 'creationTime', _now()),
      );
}

class ServiceAlert {
  final int id;
  final String customerName;
  final String customerPhone;
  final String vehiclePlate;
  final String serviceType;
  final int intervalKm;
  final int dueDaysLeft;
  final String dueDateString;
  final int dueTimestamp;

  /// UPCOMING, DUE_SOON, OVERDUE, COMPLETED, SERVICED
  final String status;
  final String reminderNotes;

  ServiceAlert({
    this.id = 0,
    required this.customerName,
    required this.customerPhone,
    required this.vehiclePlate,
    required this.serviceType,
    this.intervalKm = 5000,
    this.dueDaysLeft = 0,
    required this.dueDateString,
    int? dueTimestamp,
    this.status = 'DUE_SOON',
    this.reminderNotes = '',
  }) : dueTimestamp = dueTimestamp ?? _now();

  ServiceAlert copyWith({int? id, String? status}) => ServiceAlert(
        id: id ?? this.id,
        customerName: customerName,
        customerPhone: customerPhone,
        vehiclePlate: vehiclePlate,
        serviceType: serviceType,
        intervalKm: intervalKm,
        dueDaysLeft: dueDaysLeft,
        dueDateString: dueDateString,
        dueTimestamp: dueTimestamp,
        status: status ?? this.status,
        reminderNotes: reminderNotes,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'vehiclePlate': vehiclePlate,
        'serviceType': serviceType,
        'intervalKm': intervalKm,
        'dueDaysLeft': dueDaysLeft,
        'dueDateString': dueDateString,
        'dueTimestamp': dueTimestamp,
        'status': status,
        'reminderNotes': reminderNotes,
      };

  factory ServiceAlert.fromMap(Map<String, Object?> m) => ServiceAlert(
        id: readInt(m, 'id'),
        customerName: readStr(m, 'customerName'),
        customerPhone: readStr(m, 'customerPhone'),
        vehiclePlate: readStr(m, 'vehiclePlate'),
        serviceType: readStr(m, 'serviceType'),
        intervalKm: readInt(m, 'intervalKm', 5000),
        dueDaysLeft: readInt(m, 'dueDaysLeft'),
        dueDateString: readStr(m, 'dueDateString'),
        dueTimestamp: readInt(m, 'dueTimestamp', _now()),
        status: readStr(m, 'status', 'DUE_SOON'),
        reminderNotes: readStr(m, 'reminderNotes'),
      );
}

/// Everything one workshop owns, as one value — what a cloud pull returns and a push uploads.
class GarageSnapshot {
  final List<JobCard> jobCards;
  final List<CashItem> cashItems;
  final List<InventoryItem> inventoryItems;
  final List<ServiceMembership> memberships;
  final List<CustomerProfile> customers;
  final List<ServiceAlert> serviceAlerts;
  final List<TeamMember> teamMembers;
  final List<StockIssue> stockIssues;
  final List<Team> teams;
  final List<Role> roles;

  const GarageSnapshot({
    this.jobCards = const [],
    this.cashItems = const [],
    this.inventoryItems = const [],
    this.memberships = const [],
    this.customers = const [],
    this.serviceAlerts = const [],
    this.teamMembers = const [],
    this.stockIssues = const [],
    this.teams = const [],
    this.roles = const [],
  });

  int get total =>
      jobCards.length +
      cashItems.length +
      inventoryItems.length +
      memberships.length +
      customers.length +
      serviceAlerts.length +
      teamMembers.length +
      stockIssues.length +
      teams.length +
      roles.length;

  bool get isEmpty => total == 0;
}
