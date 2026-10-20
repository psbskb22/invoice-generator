import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/invoice_entity.dart';

abstract class InvoiceRepository {
  Future<Either<Failure, InvoiceEntity>> createInvoice(InvoiceEntity invoice);
  Future<Either<Failure, InvoiceEntity>> updateInvoice(InvoiceEntity invoice);
  Future<Either<Failure, InvoiceEntity>> getInvoice(String invoiceId);
  Future<Either<Failure, List<InvoiceEntity>>> getInvoices(String userId);
  Future<Either<Failure, void>> deleteInvoice(String invoiceId);
  Future<Either<Failure, String>> generateInvoiceNumber(String userId);
}
