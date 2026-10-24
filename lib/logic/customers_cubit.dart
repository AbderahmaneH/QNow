import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/models/customer.dart';
import '../data/repositories/customer_repository.dart';

class CustomersState extends Equatable {
  const CustomersState({this.query = '', this.customers = const [], this.loading = true, this.error});

  final String query;
  final List<Customer> customers;
  final bool loading;
  final Object? error;

  @override
  List<Object?> get props => [query, customers, loading, error?.toString()];
}

class CustomersCubit extends Cubit<CustomersState> {
  CustomersCubit({required this.businessId, required CustomerRepository customers})
      : _customers = customers,
        super(const CustomersState());

  final String businessId;
  final CustomerRepository _customers;
  Timer? _debounce;
  int _request = 0;

  Future<void> load() async {
    final request = ++_request;
    emit(CustomersState(query: state.query, customers: state.customers, loading: true));
    try {
      final list = await _customers.search(businessId, state.query);
      if (request == _request) emit(CustomersState(query: state.query, customers: list, loading: false));
    } catch (error) {
      if (request == _request) {
        emit(CustomersState(query: state.query, customers: state.customers, loading: false, error: error));
      }
    }
  }

  /// Searches as the user types, waiting for a short pause first.
  void search(String query) {
    emit(CustomersState(query: query, customers: state.customers, loading: true));
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), load);
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }
}
