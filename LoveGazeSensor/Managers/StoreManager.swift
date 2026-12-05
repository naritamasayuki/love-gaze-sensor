import Foundation
import StoreKit
import os

/// StoreKit 2 を用いたプレミアムプラン（買い切り）の購入・復元マネージャー
@MainActor
final class StoreManager: ObservableObject {
    /// App Store Connect で設定するプレミアムプランの製品 ID（非消耗型）
    static let premiumProductID = "com.antigravity.lovegazesensor.premium"

    @Published private(set) var premiumProduct: Product?
    @Published private(set) var isPremium = false
    @Published private(set) var isLoading = false
    @Published var statusMessage: String?

    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "LoveGazeSensor",
        category: "StoreManager"
    )
    private var updatesTask: Task<Void, Never>?

    init() {
        updatesTask = listenForTransactions()
        Task {
            await refreshEntitlements()
            await loadProducts()
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    /// App Store から製品情報を取得する
    func loadProducts() async {
        do {
            let products = try await Product.products(for: [Self.premiumProductID])
            premiumProduct = products.first
        } catch {
            logger.error("製品情報の取得に失敗しました: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// 現在の購入済みエンタイトルメントを確認する
    func refreshEntitlements() async {
        var unlocked = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.premiumProductID,
               transaction.revocationDate == nil {
                unlocked = true
            }
        }
        isPremium = unlocked
    }

    /// プレミアムプランを購入する
    func purchase() async {
        guard let product = premiumProduct else {
            statusMessage = String(localized: "store.error.product_unavailable")
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    isPremium = true
                    statusMessage = String(localized: "store.status.purchased")
                    logger.info("プレミアムプランの購入が完了しました")
                case .unverified(_, let error):
                    logger.error("トランザクション検証失敗: \(error.localizedDescription, privacy: .public)")
                    statusMessage = String(localized: "store.error.verification_failed")
                }
            case .userCancelled:
                logger.info("ユーザーにより購入がキャンセルされました")
            case .pending:
                statusMessage = String(localized: "store.status.pending")
            @unknown default:
                break
            }
        } catch {
            logger.error("購入処理でエラーが発生しました: \(error.localizedDescription, privacy: .public)")
            statusMessage = String(localized: "store.error.purchase_failed")
        }
    }

    /// 購入履歴を復元する
    func restorePurchases() async {
        isLoading = true
        defer { isLoading = false }

        do {
            try await AppStore.sync()
            await refreshEntitlements()
            statusMessage = isPremium
                ? String(localized: "store.status.restored")
                : String(localized: "store.status.nothing_to_restore")
        } catch {
            logger.error("購入復元に失敗しました: \(error.localizedDescription, privacy: .public)")
            statusMessage = String(localized: "store.error.restore_failed")
        }
    }

    /// バックグラウンドでのトランザクション更新を監視する
    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await self?.refreshEntitlements()
                }
            }
        }
    }
}
