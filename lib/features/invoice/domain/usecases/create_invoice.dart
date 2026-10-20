import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/invoice_entity.dart';
import '../repositories/invoice_repository.dart';

class CreateInvoice implements UseCase<InvoiceEntity, CreateInvoiceParams> {
  final InvoiceRepository repository;

  CreateInvoice(this.repository);

  @override
  Future<Either<Failure, InvoiceEntity>> call(
    CreateInvoiceParams params,
  ) async {
    return await repository.createInvoice(params.invoice);
  }
}

class CreateInvoiceParams extends Equatable {
  final InvoiceEntity invoice;

  const CreateInvoiceParams(this.invoice);

  @override
  List<Object> get props => [invoice];
}
