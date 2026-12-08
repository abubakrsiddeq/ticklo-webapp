import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/print_repository.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/domain/print_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/paper_batch_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/paper_quantity_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/paper_sales_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/paper_tickets_screen.dart';

/// M7 (D-140): paper tickets home, batch, sellers & cash and "how many", on a
/// small phone, plus the hisaab numbers against the website's rules.
void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const org = Org(id: 'o', slug: 'lms', name: 'LUMS Music Society', status: 'approved', role: 'owner');
  final now = DateTime.now();
  final starts = now.add(const Duration(days: 5));
  final event = OrgEvent(
    id: 'e1',
    slug: 'winter-gala',
    name: 'Winter Gala 2026',
    status: 'published',
    format: 'single',
    startsAt: starts,
    endsAt: starts.add(const Duration(hours: 4)),
    visibility: 'public',
    capacity: 300,
  );
  final settled = now.subtract(const Duration(hours: 2));

  SaleTicket t(
    int n, {
    String status = 'valid',
    String? sale,
    String? seller,
    String? method,
    String? source,
    DateTime? soldAt,
    String batch = 'b1',
    String type = 't1',
  }) => SaleTicket(
    serialNo: n,
    prefix: batch == 'b1' ? 'QWL' : 'VIP',
    status: status,
    typeName: type == 't1' ? 'General Entry' : 'VIP Lounge',
    pricePaisa: type == 't1' ? 120000 : 250000,
    batchId: batch,
    ticketTypeId: type,
    saleStatus: sale,
    saleSource: source,
    saleMethod: method,
    soldAt: soldAt,
    sellerId: seller,
  );

  final tickets = [
    t(1, sale: 'sold', seller: 's1', method: 'cash', status: 'checked_in'),
    t(2, sale: 'sold', seller: 's1', method: 'jazzcash'),
    t(3, sale: 'comp', seller: 's1'),
    t(4, sale: 'returned', seller: 's1', status: 'cancelled'),
    t(5, seller: 's1'),
    t(6, sale: 'sold', seller: 's2', method: 'cash', soldAt: now),
    t(7, sale: 'sold', seller: 's2', source: 'scan'),
    t(8, seller: 's2'),
    t(9, status: 'cancelled'),
    t(10),
    t(11, batch: 'b2', type: 't2'),
  ];
  final sellers = [
    const SaleSeller(id: 's1', name: 'Hamza Sheikh', userId: 'u2'),
    SaleSeller(id: 's2', name: 'Ali Raza', phone: '+923214455667', settledAt: settled),
  ];
  final cash = [
    CashEntry(id: 'c1', sellerId: 's1', amountPaisa: 240000, method: 'cash', createdAt: now),
    CashEntry(id: 'c2', sellerId: 's2', amountPaisa: 120000, method: 'cash', createdAt: now, note: 'first part'),
  ];
  final batches = [
    PrintBatch(
      id: 'b2',
      prefix: 'VIP',
      firstSerial: 11,
      quantity: 1,
      createdAt: now,
      ticketTypeId: 't2',
      typeName: 'VIP Lounge',
      pricePaisa: 250000,
    ),
    PrintBatch(
      id: 'b1',
      prefix: 'QWL',
      firstSerial: 1,
      quantity: 10,
      createdAt: now.subtract(const Duration(days: 1)),
      ticketTypeId: 't1',
      typeName: 'General Entry',
      pricePaisa: 120000,
      downloadCount: 2,
      printingCostPaisa: 50000,
    ),
  ];

  PaperData data({List<PrintBatch>? b, OrgEvent? e, bool sharedStock = false}) {
    final bs = b ?? batches;
    final ts = bs.isEmpty ? <SaleTicket>[] : tickets;
    return PaperData(
      org: org,
      event: e ?? event,
      batches: bs,
      batchCounts: {
        for (final x in bs) x.id: PaperCounts.of(ts.where((y) => y.batchId == x.id)),
      },
      types: [
        PaperType(
          id: 't1',
          name: 'General Entry',
          pricePaisa: 120000,
          quantity: 300,
          remaining: 180,
          counts: PaperCounts.of(ts.where((y) => y.ticketTypeId == 't1')),
          prefix: bs.isEmpty ? null : 'QWL',
        ),
        PaperType(
          id: 't2',
          name: 'VIP Lounge',
          pricePaisa: 250000,
          quantity: 50,
          remaining: 40,
          counts: PaperCounts.of(ts.where((y) => y.ticketTypeId == 't2')),
          prefix: bs.isEmpty ? null : 'VIP',
        ),
      ],
      summary: computeSalesSummary(ts, sellers, cash, printingCost: bs.isEmpty ? 0 : 50000),
      sellers: sellers,
      cash: cash,
      team: const [TeamPerson(userId: 'u2', name: 'Hamza Sheikh', role: 'member')],
      nextSerial: 101,
      sharedPrintStock: sharedStock,
    );
  }

  Future<void> pump(WidgetTester tester, Widget screen, {PaperData? d, PaperBatchData? batch}) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          paperDataProvider.overrideWith((ref, k) async => d ?? data()),
          paperBatchProvider.overrideWith((ref, k) async => batch),
        ],
        child: MaterialApp(theme: buildTheme(Brightness.light), home: screen),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) =>
      tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);

  testWidgets('paper home: sales card, stats, types and batches', (tester) async {
    await pump(tester, const PaperTicketsScreen(society: 'lms', event: 'winter-gala'));
    expect(find.text('Paper sales & cash'), findsOneWidget);
    // 4 sold × Rs 1,200
    expect(find.text('Rs 4,800'), findsOneWidget);
    expect(find.text('Can still print'), findsOneWidget);
    expect(find.text('220'), findsOneWidget);
    await scrollTo(tester, find.text('General Entry (QWL)'));
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Ready'), findsOneWidget);
    await scrollTo(tester, find.text('QWL-0001 to QWL-0010'));
    expect(find.text('PDF downloaded 2x'), findsOneWidget);
    await tester.tap(find.text('New batch'));
    await tester.pumpAndSettle();
    expect(find.text('Same design as before'), findsOneWidget);
    expect(find.text('Open the ticket editor'), findsOneWidget);
  });

  testWidgets('paper home without batches explains the steps', (tester) async {
    await pump(tester, const PaperTicketsScreen(society: 'lms', event: 'winter-gala'), d: data(b: const []));
    await scrollTo(tester, find.text('Create the first batch'));
    expect(find.text('Sell paper tickets at the gate'), findsOneWidget);
  });

  testWidgets('paper home: a draft event cannot print yet', (tester) async {
    final draft = OrgEvent(
      id: 'e1',
      slug: 'winter-gala',
      name: 'Winter Gala 2026',
      status: 'draft',
      format: 'single',
      startsAt: starts,
      endsAt: starts.add(const Duration(hours: 4)),
      visibility: 'public',
      capacity: 300,
    );
    await pump(tester, const PaperTicketsScreen(society: 'lms', event: 'winter-gala'), d: data(b: const [], e: draft));
    expect(find.textContaining('once TickLO has approved'), findsOneWidget);
    expect(find.text('New batch'), findsNothing);
  });

  testWidgets('sellers & cash: hisaab, sellers, cash sheet', (tester) async {
    await pump(tester, const PaperSalesScreen(society: 'lms', event: 'winter-gala'));
    expect(find.text('Expected from sales (4)'), findsOneWidget);
    expect(find.text('Difference due'), findsOneWidget);
    expect(find.text('Rs 1,200'), findsWidgets);
    expect(find.text('Net paper revenue'), findsOneWidget);
    await scrollTo(tester, find.text('Record cash'));
    await tester.ensureVisible(find.text('Record cash').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record cash').first);
    await tester.pumpAndSettle();
    expect(find.text('Money received: Organizer (no seller)'), findsOneWidget);
    Navigator.of(tester.element(find.text('Money received: Organizer (no seller)'))).pop();
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Send link on WhatsApp'));
    await scrollTo(tester, find.text('Reopen account'));
    expect(find.text('Settled'), findsOneWidget);
    await scrollTo(tester, find.textContaining('Tickets were scanned after'));
  });

  testWidgets('sellers & cash: update tickets sheet checks the serial', (tester) async {
    await pump(tester, const PaperSalesScreen(society: 'lms', event: 'winter-gala'));
    await scrollTo(tester, find.text('Update tickets'));
    await tester.tap(find.text('Update tickets'));
    await tester.pumpAndSettle();
    expect(find.text('Give to seller'), findsWidgets);
    await tester.tap(find.text('Mark sold'));
    await tester.pumpAndSettle();
    expect(find.text('Paid by'), findsOneWidget);
    final sheet = find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.widgetWithText(FilledButton, 'Mark sold'), 300, scrollable: sheet);
    await tester.tap(find.widgetWithText(FilledButton, 'Mark sold'));
    await tester.pump();
    await tester.scrollUntilVisible(find.textContaining('Enter a serial number'), -300, scrollable: sheet);
  });

  testWidgets('shared stock mode lets the organizer skip fixed seller assignments', (tester) async {
    await pump(
      tester,
      const PaperSalesScreen(society: 'lms', event: 'winter-gala'),
      d: data(sharedStock: true),
    );
    await scrollTo(tester, find.text('Let every seller sell any ticket'));
    expect(find.text('Let every seller sell any ticket'), findsOneWidget);
    await scrollTo(tester, find.text('Update tickets'));
    await tester.tap(find.text('Update tickets'));
    await tester.pumpAndSettle();
    expect(find.text('Give to seller'), findsNothing);
    expect(find.text('Mark sold'), findsWidgets);
  });

  PaperBatchData batchData() => PaperBatchData(
    org: org,
    event: event,
    batch: batches[1],
    tickets: [
      PaperTicket(
        id: 'k1',
        code: 'A',
        serialNo: 42,
        serial: 'QWL-0042',
        status: 'valid',
        buyer: 'Hamza Sheikh',
        phone: '+923001234567',
        saleStatus: 'sold',
        saleMethod: 'cash',
      ),
      PaperTicket(
        id: 'k2',
        code: 'B',
        serialNo: 41,
        serial: 'QWL-0041',
        status: 'checked_in',
        buyer: 'Bilal Raza',
        saleStatus: 'sold',
        checkedInAt: now,
        checkedInBy: 'Sana',
      ),
      const PaperTicket(id: 'k3', code: 'C', serialNo: 40, serial: 'QWL-0040', status: 'valid', seller: 'Desk 2'),
      const PaperTicket(id: 'k4', code: 'D', serialNo: 12, serial: 'QWL-0012', status: 'cancelled'),
    ],
  );

  testWidgets('batch: filters, rows, buyer sheet, void checks', (tester) async {
    await pump(
      tester,
      const PaperBatchScreen(society: 'lms', event: 'winter-gala', batchId: 'b1'),
      batch: batchData(),
    );
    expect(find.text('General Entry (QWL)'), findsOneWidget);
    expect(find.text('Edit design (same QRs)'), findsOneWidget);
    expect(find.text('All (4)'), findsOneWidget);
    expect(find.text('Sold (2)'), findsOneWidget);
    expect(find.textContaining('Checked in'), findsOneWidget);
    expect(find.text('With Desk 2'), findsOneWidget);
    await tester.ensureVisible(find.text('Voided (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voided (1)'));
    await tester.pumpAndSettle();
    expect(find.text('QWL-0012'), findsOneWidget);
    expect(find.text('QWL-0042'), findsNothing);
    await tester.ensureVisible(find.text('All (4)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All (4)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('QWL-0042'));
    await tester.pumpAndSettle();
    expect(find.text('Buyer of QWL-0042'), findsOneWidget);
    Navigator.of(tester.element(find.text('Buyer of QWL-0042'))).pop();
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Void serial range'));
    await tester.ensureVisible(find.text('Void serial range'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Void serial range'));
    await tester.pump();
    expect(find.text('Please give a reason'), findsOneWidget);
    expect(find.text('Enter a serial number'), findsOneWidget);
  });

  testWidgets('how many: serial preview and limits', (tester) async {
    await pump(
      tester,
      const PaperQuantityScreen(society: 'lms', event: 'winter-gala', ticketTypeId: 't1', sourceBatchId: 'b1'),
    );
    expect(find.textContaining('Same design as Batch 1'), findsOneWidget);
    expect(find.textContaining('numbered QWL-0101 to QWL-0200'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'e.g. 150'), '500');
    await tester.pump();
    await tester.ensureVisible(find.text('Create batch'));
    await tester.tap(find.text('Create batch'));
    await tester.pump();
    expect(find.text('At most 180 tickets for this batch'), findsOneWidget);
  });

  group('paper hisaab (D-041)', () {
    test('seller accounts follow the website', () {
      final s = computeSalesSummary(tickets, sellers, cash, printingCost: 50000);
      expect(s.sellers.map((a) => a.name), ['Organizer (no seller)', 'Hamza Sheikh', 'Ali Raza']);
      final hamza = s.sellers[1];
      expect((hamza.given, hamza.sold, hamza.comp, hamza.returned, hamza.inStock), (5, 2, 1, 1, 1));
      expect((hamza.used, hamza.noShow), (1, 2));
      expect(hamza.expected, 240000);
      expect(hamza.difference, 0);
      expect(hamza.ranges, 'QWL-0001 to 0003, QWL-0005');
      final ali = s.sellers[2];
      expect((ali.sold, ali.soldAtGate, ali.difference), (2, 1, -120000));
      expect(ali.changedAfterSettle, isTrue);
      final o = s.sellers[0];
      expect((o.voided, o.inStock), (1, 2));
      expect((s.totals.sold, s.totals.expected, s.totals.cash), (4, 480000, 360000));
      expect((s.outstanding, s.net), (120000, 310000));
      expect(s.byType.first.revenue, 480000);
      expect(s.totals.byMethod.first.method, 'cash');
    });

    test('serials, methods, counts and labels', () {
      expect(parseSerial('qwl-12'), 12);
      expect(parseSerial(' 0007 '), 7);
      expect(parseSerial('abc'), isNull);
      expect(serialLabel('QWL', 12345), 'QWL-12345');
      expect(compressSerials(const [(prefix: 'A', serialNo: 2), (prefix: 'A', serialNo: 1)]), 'A-0001 to 0002');
      expect(methodLabel('easypaisa'), 'EasyPaisa');
      expect(methodLabel(null), 'Not recorded');
      expect(isValidPrefix('qwl'), isTrue);
      expect(isValidPrefix('TOOLONG7'), isFalse);
      final c = PaperCounts.of(tickets.where((x) => x.batchId == 'b1'));
      expect((c.printed, c.inStock, c.sold, c.used, c.returned, c.voided), (10, 3, 5, 1, 1, 1));
      const found = PaperTicket(id: 'x', code: 'c', serialNo: 1, serial: 'A-0001', status: 'valid', saleStatus: 'sold', saleSource: 'scan');
      expect(found.sale, 'Sold · found at gate');
      expect(found.matches(PaperFilter.sold), isTrue);
      expect(found.matches(PaperFilter.inStock), isFalse);
    });

    test('WhatsApp link and CSV', () {
      final url = sellerWhatsApp(name: 'Hamza', phone: '0300 1234567', eventName: 'Gala', sellUrl: 'https://x/sell/e1');
      expect(url.toString(), startsWith('https://wa.me/923001234567?text='));
      expect(Uri.decodeComponent(url.query), contains('https://x/sell/e1'));
      final s = computeSalesSummary(tickets, sellers, cash, printingCost: 50000);
      final csv = paperSalesCsv(s, [
        ...cash,
        CashEntry(id: 'c3', amountPaisa: -1000, method: 'cash', createdAt: now, note: '=SUM(A1)'),
      ]);
      expect(csv, startsWith('\uFEFFRow,Seller,Phone'));
      expect(csv, contains('Seller,Hamza Sheikh,,"QWL-0001 to 0003, QWL-0005"'));
      expect(csv, contains("'=SUM(A1)"));
      expect(csv, contains('Printing cost (Rs),500.00'));
      expect(csv.contains('\u2014'), isFalse);
    });
  });
}
