import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/invoice_entity.dart';
import '../repositories/invoice_repository.dart';

class GetInvoices implements UseCase<List<InvoiceEntity>, GetInvoicesParams> {
  final InvoiceRepository repository;

  GetInvoices(this.repository);

  @override
  Future<Either<Failure, List<InvoiceEntity>>> call(
    GetInvoicesParams params,
  ) async {
    return await repository.getInvoices(params.userId);
  }
}

class GetInvoicesParams extends Equatable {
  final String userId;

  const GetInvoicesParams(this.userId);

  @override
  List<Object> get props => [userId];
}
