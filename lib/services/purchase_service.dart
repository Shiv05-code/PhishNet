import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'aws_subscription_service.dart';

class PurchaseService {
  PurchaseService._();

  static final PurchaseService instance = PurchaseService._();

  static const String monthlyProductId = 'com.phishnet.plus.monthly';
  static const String yearlyProductId = 'com.phishnet.plus.yearly';

  static const Set<String> productIds = {monthlyProductId, yearlyProductId};

  final InAppPurchase _iap = InAppPurchase.instance;

  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  final Set<String> _processingTransactions = {};
  void Function()? _onChanged;
  Future<bool> Function(PurchaseDetails)? _onVerifiedPurchase;

  List<ProductDetails> products = [];

  bool storeAvailable = false;
  bool purchasePending = false;
  String? errorMessage;

  Future<void> initialize({
    required void Function() onChanged,
    required Future<bool> Function(PurchaseDetails purchase) onVerifiedPurchase,
  }) async {
    _onChanged = onChanged;
    _onVerifiedPurchase = onVerifiedPurchase;

    try {
      storeAvailable = await _iap.isAvailable();
    } catch (e) {
      storeAvailable = false;
    }

    if (!storeAvailable) {
      errorMessage = 'The App Store is currently unavailable.';
      _onChanged?.call();
      return;
    }

    _purchaseSubscription ??= _iap.purchaseStream.listen(
      (purchases) async {
        for (final purchase in purchases) {
          await _handlePurchase(
            purchase,
            onChanged: () => _onChanged?.call(),
            onVerifiedPurchase: (purchase) async {
              final callback = _onVerifiedPurchase;

              if (callback == null) return false;

              return await callback(purchase);
            },
          );
        }
      },
      onError: (error) {
        purchasePending = _processingTransactions.isNotEmpty;
        errorMessage = 'Unable to process App Store updates.';
        _onChanged?.call();
      },
    );

    await loadProducts();
    _onChanged?.call();
  }

  Future<void> loadProducts() async {
    final response = await _iap.queryProductDetails(productIds);

    if (response.error != null) {
      errorMessage = response.error!.message;
      return;
    }

    if (response.notFoundIDs.isNotEmpty) {
      errorMessage =
          'Missing App Store products: ${response.notFoundIDs.join(', ')}';
    }

    products = response.productDetails;
  }

  ProductDetails? productFor(String productId) {
    for (final product in products) {
      if (product.id == productId) {
        return product;
      }
    }

    return null;
  }

  Future<void> purchase(ProductDetails product) async {
    if (purchasePending) return;

    purchasePending = true;
    errorMessage = null;

    try {
      final appAccountToken = await AwsSubscriptionService.instance
          .getAccountToken();

      final purchaseParam = PurchaseParam(
        productDetails: product,
        applicationUserName: appAccountToken,
      );

      final started = await _iap.buyNonConsumable(purchaseParam: purchaseParam);

      if (!started) {
        throw StateError('StoreKit could not start the purchase.');
      }

      debugPrint('STOREKIT: Purchase started for ${product.id}');
    } catch (_) {
      purchasePending = _processingTransactions.isNotEmpty;
      rethrow;
    }
  }

  Future<void> restorePurchases() async {
    errorMessage = null;
    await _iap.restorePurchases();
  }

  Future<void> _handlePurchase(
    PurchaseDetails purchase, {
    required void Function() onChanged,
    required Future<bool> Function(PurchaseDetails purchase) onVerifiedPurchase,
  }) async {
    switch (purchase.status) {
      case PurchaseStatus.pending:
        purchasePending = true;
        break;

      case PurchaseStatus.error:
        purchasePending = false;
        errorMessage = purchase.error?.message ?? 'Purchase failed.';
        break;

      case PurchaseStatus.canceled:
        purchasePending = false;
        break;

      case PurchaseStatus.purchased:
      case PurchaseStatus.restored:
        final transactionId = purchase.purchaseID;

        if (transactionId == null ||
            !RegExp(r'^[0-9]{1,30}$').hasMatch(transactionId)) {
          purchasePending = false;
          errorMessage = 'Missing or invalid transaction information.';
          break;
        }

        if (!_processingTransactions.add(transactionId)) {
          return;
        }

        purchasePending = true;
        errorMessage = null;
        onChanged();

        try {
          final verified = await onVerifiedPurchase(purchase);

          if (!verified) {
            errorMessage = 'Purchase verification failed. Please try again.';
            break;
          }

          if (purchase.pendingCompletePurchase) {
            await _iap.completePurchase(purchase);

            debugPrint('STOREKIT: Transaction completion succeeded');
          }
        } catch (e) {
          debugPrint('PURCHASE PROCESSING ERROR: ${e.runtimeType}');

          errorMessage = 'Purchase processing could not be completed.';
        } finally {
          _processingTransactions.remove(transactionId);
          purchasePending = _processingTransactions.isNotEmpty;
        }

        break;
    }

    onChanged();
  }

  Future<void> dispose() async {
    await _purchaseSubscription?.cancel();
    _purchaseSubscription = null;
  }
}
