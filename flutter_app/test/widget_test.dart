import 'package:flutter_test/flutter_test.dart';
import 'package:garage_guru/data/invoice.dart';
import 'package:garage_guru/data/models.dart';
import 'package:garage_guru/data/permissions.dart';
import 'package:garage_guru/i18n/strings.dart';
import 'package:garage_guru/ui/screens/reports_screen.dart';
import 'package:garage_guru/ui/screens/service_alerts_screen.dart';

void main() {
  group('invoice items', () {
    test('new format round-trips with unit price', () {
      final entry = formatInvoiceItem('Brake Pad', 2, 450);
      expect(entry, 'Brake Pad (2) @ ₹450.00');
      final rows = parseInvoiceItems('', entry);
      expect(rows.single.description, 'Brake Pad');
      expect(rows.single.qty, 2);
      expect(rows.single.price, 450);
      expect(rows.single.isService, isFalse);
    });

    test('legacy dash format: material figure is a line total, service figure is per unit', () {
      final material = parseInvoiceItems('', 'Clutch Cable (2) - ₹300').single;
      expect(material.qty, 2);
      expect(material.price, 150);
      final service = parseInvoiceItems('Wash (2) - ₹300', '').single;
      expect(service.price, 300);
      expect(service.isService, isTrue);
    });

    test('commas and brackets in names cannot break the stored list', () {
      final entry = formatInvoiceItem('Oil, 1L (Castrol)', 1, 100);
      expect(entry.contains(','), isFalse);
      expect(parseInvoiceItems(entry, '').length, 1);
    });

    test('source index points at the right duplicate', () {
      final a = formatInvoiceItem('Bolt', 1, 10);
      final rows = parseInvoiceItems('', '$a,$a');
      expect(rows.map((r) => r.sourceIndex), [0, 1]);
    });
  });

  group('amount in words', () {
    test('Indian numbering', () {
      expect(convertAmountToWords(0), 'Zero');
      expect(convertAmountToWords(1250), 'One Thousand Two Hundred Fifty Rupees Only');
      expect(convertAmountToWords(150000), 'One Lakh Fifty Thousand Rupees Only');
    });
  });

  test('next service date clamps to the month end', () {
    final jan31 = DateTime(2026, 1, 31).millisecondsSinceEpoch;
    expect(nextServiceDueDate(jan31), '30-04-2026');
  });

  test('alert status thresholds', () {
    expect(alertStatusFor(0), 'OVERDUE');
    expect(alertStatusFor(-2), 'OVERDUE');
    expect(alertStatusFor(3), 'DUE_SOON');
    expect(alertStatusFor(4), 'UPCOMING');
  });

  test('report ignores services for low stock and stock value', () {
    final inv = [
      const InventoryItem(name: 'Wash', stockType: 'Service', quantity: 0, minStockAlert: 0, unitPrice: 200),
      const InventoryItem(name: 'Pad', quantity: 2, minStockAlert: 3, unitPrice: 100),
    ];
    final r = buildReport(ReportPeriod.all, const [], const [], inv, const []);
    expect(r.lowStockCount, 1);
    expect(r.stockValue, 200);
  });

  test('permissions survive a JSON round trip', () {
    final p = PermissionSet.viewOnlyDefaults().withAction(AppModule.jobCards, PermissionAction.edit, true);
    final back = PermissionSet.fromJson(p.toJson());
    expect(back.can(AppModule.jobCards, PermissionAction.edit), isTrue);
    expect(back.canView(AppModule.jobCards), isTrue);
  });

  test('every language has every key', () {
    expect(Strings.missingIn('hi'), isEmpty);
    expect(Strings.missingIn('mr'), isEmpty);
  });
}
