import 'package:just_firebase/just_firebase.dart';
import '../../../../core/error/exceptions.dart';
import '../models/invoice_model.dart';

abstract class InvoiceRemoteDataSource {
  Future<InvoiceModel> createInvoice(InvoiceModel invoice);
  Future<InvoiceModel> updateInvoice(InvoiceModel invoice);
  Future<InvoiceModel> getInvoice(String invoiceId);
  Future<List<InvoiceModel>> getInvoices(String userId);
  Future<void> deleteInvoice(String invoiceId);
  Future<String> generateInvoiceNumber(String userId);
}

class InvoiceRemoteDataSourceImpl implements InvoiceRemoteDataSource {
  final JustFirestore firestore;

  InvoiceRemoteDataSourceImpl({required this.firestore});

  @override
  Future<InvoiceModel> createInvoice(InvoiceModel invoice) async {
    final error = await firestore.setDocument(
      'invoices/${invoice.id}',
      invoice.toJson(),
    );
    if (error != null) {
      throw ServerException('Failed to create invoice: ${error.message}');
    }
    return invoice;
  }

  @override
  Future<InvoiceModel> updateInvoice(InvoiceModel invoice) async {
    final error = await firestore.updateDocument(
      'invoices/${invoice.id}',
      invoice.toJson(),
    );
    if (error != null) {
      throw ServerException('Failed to update invoice: ${error.message}');
    }
    return invoice;
  }

  @override
  Future<InvoiceModel> getInvoice(String invoiceId) async {
    return switch (await firestore.getDocument('invoices/$invoiceId')) {
      FirestoreSuccess(:final value?) => InvoiceModel.fromJson(value.data),
      FirestoreSuccess() => throw ServerException('Invoice not found'),
      FirestoreFailure(:final error) =>
        throw ServerException('Failed to get invoice: ${error.message}'),
    };
  }

  @override
  Future<List<InvoiceModel>> getInvoices(String userId) async {
    final result = await firestore.getCollection(
      'invoices',
      query: JustFirestoreQuery(
        filters: [JustFirestoreFilter('userId', FilterOperator.isEqualTo, userId)],
        orderBy: const [
          JustFirestoreOrderBy('createdAt', OrderDirection.descending),
        ],
      ),
    );

    return switch (result) {
      FirestoreSuccess(:final value) =>
        value.map((doc) => InvoiceModel.fromJson(doc.data)).toList(),
      FirestoreFailure(:final error) =>
        throw ServerException('Failed to get invoices: ${error.message}'),
    };
  }

  @override
  Future<void> deleteInvoice(String invoiceId) async {
    final error = await firestore.deleteDocument('invoices/$invoiceId');
    if (error != null) {
      throw ServerException('Failed to delete invoice: ${error.message}');
    }
  }

  @override
  Future<String> generateInvoiceNumber(String userId) async {
    // Count this user's invoices on the server instead of downloading them
    final result = await firestore.count(
      'invoices',
      query: JustFirestoreQuery(
        filters: [JustFirestoreFilter('userId', FilterOperator.isEqualTo, userId)],
      ),
    );

    return switch (result) {
      FirestoreSuccess(:final value) =>
        'INV-${DateTime.now().year}-${(value + 1).toString().padLeft(4, '0')}',
      FirestoreFailure(:final error) => throw ServerException(
        'Failed to generate invoice number: ${error.message}',
      ),
    };
  }
}
