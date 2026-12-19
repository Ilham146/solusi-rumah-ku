import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PaginatedWalletModel parses summary and entries safely', () {
    final model = PaginatedWalletModel.fromJson({
      'data': {
        'summary': {
          'currency': 'IDR',
          'available_balance': 65750,
          'pending_payout_amount': 50000,
          'total_paid_out': 0,
          'total_earned_net': 80750,
          'total_commission_charged': 29250,
          'total_cash_commission_due': 15000,
          'total_refund_reversals': 0,
          'commission_rate_bps': 1500,
          'commission_rate_percent': '15',
          'commission_base': 'invoice_total',
          'min_payout_amount': 50000,
          'can_request_payout': true,
        },
        'entries': [
          {
            'public_id': 'ent-1',
            'entry_type': 'earning_credit',
            'direction': 'credit',
            'gross_amount': 95000,
            'commission_rate_bps': 1500,
            'commission_amount': 14250,
            'delta_amount': 80750,
            'balance_after': 80750,
            'currency': 'IDR',
            'description': 'Pendapatan bersih pesanan online',
            'metadata': {'payment_method': 'gateway'},
            'created_at': '2026-12-19T10:00:00+08:00',
          },
          {
            'public_id': 'ent-2',
            'entry_type': 'commission_debit',
            'direction': 'debit',
            'gross_amount': 100000,
            'commission_rate_bps': 1500,
            'commission_amount': 15000,
            'delta_amount': -15000,
            'balance_after': 65750,
            'currency': 'IDR',
            'description': 'Komisi platform pesanan tunai',
            'metadata': {'payment_method': 'cash'},
            'created_at': '2026-12-19T11:00:00+08:00',
          },
        ],
      },
      'meta': {
        'current_page': 1,
        'last_page': 2,
        'per_page': 20,
        'total': 25,
      },
    });

    expect(model.summary.availableBalance, 65750);
    expect(model.summary.canRequestPayout, isTrue);
    expect(model.hasMore, isTrue);
    expect(model.entries.length, 2);
    expect(model.entries[0].isCredit, isTrue);
    expect(model.entries[1].isCredit, isFalse);
    expect(ledgerEntryTypeLabel(model.entries[1].entryType), 'Komisi Tunai');
  });

  test('PaginatedPayoutsModel and PayoutActionResult parse statuses', () {
    final action = PayoutActionResult.fromJson({
      'data': {
        'public_id': 'po-1',
        'payout_number': 'PO-20261219-ABC123',
        'amount': 50000,
        'currency': 'IDR',
        'bank_name': 'BCA',
        'account_number': '8800123456',
        'account_holder_name': 'Teknisi Makassar',
        'status': 'pending',
        'created_at': '2026-12-19T12:00:00+08:00',
      },
      'wallet': {
        'available_balance': 30750,
        'pending_payout_amount': 50000,
        'min_payout_amount': 50000,
        'can_request_payout': false,
      },
    });

    expect(action.payout.canCancel, isTrue);
    expect(payoutStatusLabel(action.payout.status), 'Menunggu');
    expect(action.wallet.availableBalance, 30750);
    expect(action.wallet.canRequestPayout, isFalse);

    final list = PaginatedPayoutsModel.fromJson({
      'data': [
        {
          'public_id': 'po-2',
          'payout_number': 'PO-20261219-XYZ789',
          'amount': 50000,
          'currency': 'IDR',
          'bank_name': 'BRI',
          'account_number': '1234567890',
          'account_holder_name': 'Teknisi Makassar',
          'status': 'paid',
          'transfer_reference': 'TRF-001',
        },
      ],
      'meta': {'current_page': 1, 'last_page': 1, 'per_page': 20, 'total': 1},
    });

    expect(list.hasMore, isFalse);
    expect(list.items.single.canCancel, isFalse);
    expect(list.items.single.transferReference, 'TRF-001');
  });
}