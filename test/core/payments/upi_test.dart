import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/payments/upi.dart';

void main() {
  test('builds an NPCI pay link with the amount and invoice number', () {
    expect(
      Upi.payLink(
        upiId: 'acme@okicici',
        payeeName: 'Acme Traders',
        amountPaise: 106200,
        note: 'INV/2026-27/0001',
      ),
      'upi://pay?pa=acme@okicici&pn=Acme%20Traders&am=1062.00&cu=INR'
      '&tn=INV%2F2026-27%2F0001',
    );
  });

  test('pads paise and leaves out what is missing', () {
    expect(
      Upi.payLink(upiId: ' shop@ybl ', payeeName: 'R & D', amountPaise: 5),
      'upi://pay?pa=shop@ybl&pn=R%20%26%20D&am=0.05&cu=INR',
    );
    expect(
      Upi.payLink(upiId: 'shop@ybl', payeeName: 'Shop', amountPaise: 0),
      'upi://pay?pa=shop@ybl&pn=Shop&cu=INR',
    );
  });

  test('recognises UPI IDs', () {
    expect(Upi.isValidId('acme.traders-1@okhdfcbank'), isTrue);
    expect(Upi.isValidId('9845012345@ybl'), isTrue);
    expect(Upi.isValidId('kotak@kotak811'), isTrue);
    expect(Upi.isValidId('acme'), isFalse);
    expect(Upi.isValidId('acme@'), isFalse);
    expect(Upi.isValidId('a@b'), isFalse);
    expect(Upi.isValidId('acme@1bank'), isFalse);
    expect(Upi.isValidId('ac me@ybl'), isFalse);
  });
}
