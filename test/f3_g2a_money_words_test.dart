import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_format.dart';

/// `inr` and `moneyLabel` are shared by every mentoring screen that prints money. Earnings is the one that gets a
/// negative amount: the API writes a refund as a second ledger line, minus the sale's net (REFUND_REVERSAL), and the
/// figure awaiting settlement goes below nothing when a sale already settled is refunded. The website prints it
/// `{amount < 0 ? '−' : ''}{inr(|amount|)}` (SalesPanel.tsx, LedgerStatement).
void main() {
  group('RL-1: a negative amount reads with a minus sign before the rupee, as the website prints a reversal', () {
    test('whole rupees, in Indian grouping', () {
      expect(inr(-50000), '−₹500');
      expect(inr(-119900), '−₹1,199');
      expect(inr(-12500000), '−₹1,25,000');
    });

    test('rupees and paise: the paise are the amount\'s own', () {
      expect(inr(-127499), '−₹1,274.99');
      expect(inr(-32199), '−₹321.99');
      expect(inr(-119920), '−₹1,199.20');
    });

    test('under a rupee', () {
      expect(inr(-99), '−₹0.99');
      expect(inr(-1), '−₹0.01');
    });

    test('the sign is the minus sign (U+2212) the website and the Member Discount line use, never a hyphen', () {
      expect(inr(-50000).runes.first, 0x2212);
      expect(inr(-50000), isNot(contains('-')));
    });

    test('moneyLabel: a negative amount is money, never "Free"', () {
      expect(moneyLabel(-50000), '−₹500');
      expect(moneyLabel(-119920), '−₹1,199.20');
    });
  });

  group('RL-1: nothing and positive amounts read as before', () {
    test('inr', () {
      expect(inr(0), '₹0');
      expect(inr(99), '₹0.99');
      expect(inr(50000), '₹500');
      expect(inr(119920), '₹1,199.20');
      expect(inr(1250000), '₹12,500');
      expect(inr(12500000), '₹1,25,000');
      expect(inr(879600), '₹8,796');
    });

    test('moneyLabel', () {
      expect(moneyLabel(0), 'Free');
      expect(moneyLabel(149900), '₹1,499');
    });
  });
}
