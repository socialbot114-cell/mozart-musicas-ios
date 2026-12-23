import Foundation
import Combine
import StoreKit

@MainActor
final class DonationStore: ObservableObject {
    static let productID = "musicapara.estudar.donation.r10"
    private static let maxLoadAttempts = 3

    /// Estado do carregamento do produto na App Store.
    enum ProductState: Equatable {
        case idle
        case loading
        case available
        case unavailable
        case networkError
    }

    @Published private(set) var product: StoreKit.Product?
    @Published private(set) var displayPrice: String?
    @Published private(set) var productState: ProductState = .idle
    @Published private(set) var isPurchasing = false
    @Published private(set) var isRestoringPurchase = false
    @Published private(set) var hasContributed = false
    @Published private(set) var feedback: String?

    private var updatesTask: Task<Void, Never>?

    /// Verdadeiro enquanto o produto está sendo carregado.
    var isLoadingProduct: Bool {
        productState == .loading
    }

    /// Verdadeiro quando o produto não pôde ser carregado (indisponível ou sem rede).
    var loadFailed: Bool {
        productState == .unavailable || productState == .networkError
    }

    init() {
        // Ouve transações durante toda a vida do store: compras em "Pedir para Comprar"
        // aprovadas depois, compras pendentes concluídas e reembolsos.
        updatesTask = Task { [weak self] in
            for await result in StoreKit.Transaction.updates {
                guard !Task.isCancelled, let self else { return }
                await self.handleTransactionUpdate(result)
            }
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    func loadProduct() async {
        guard product == nil, productState != .loading else { return }

        productState = .loading
        feedback = nil

        var failure: ProductState = .unavailable
        for attempt in 1...Self.maxLoadAttempts {
            do {
                let products = try await StoreKit.Product.products(for: [Self.productID])
                if let loaded = products.first {
                    product = loaded
                    displayPrice = loaded.displayPrice
                    productState = .available
                    await refreshContributionStatus()
                    return
                }
                failure = .unavailable
            } catch is CancellationError {
                productState = .idle
                return
            } catch {
                failure = Self.isNetworkError(error) ? .networkError : .unavailable
            }

            if attempt < Self.maxLoadAttempts {
                // Pausa curta e crescente antes da próxima tentativa: 0,5 s e depois 1 s.
                try? await Task.sleep(nanoseconds: UInt64(attempt) * 500_000_000)
            }
        }

        productState = failure
        if failure == .networkError {
            feedback = "Sem conexão com a App Store. Verifique a internet e toque em Tentar novamente."
        }
    }

    /// Nova tentativa de carregar o produto (botão "Tentar novamente").
    func retryLoad() async {
        guard product == nil else { return }
        await loadProduct()
    }

    func purchase() async {
        guard !hasContributed else {
            feedback = "Esta contribuição já foi registrada para sua conta."
            return
        }
        guard !isPurchasing else { return }

        guard let product else {
            feedback = "A contribuição não está disponível no momento."
            return
        }

        isPurchasing = true
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    hasContributed = true
                    feedback = "Obrigado por apoiar o desenvolvimento do app!"
                case .unverified:
                    feedback = "A App Store não conseguiu verificar a compra. Tente restaurar a compra mais tarde."
                }
            case .pending:
                feedback = "A compra está aguardando aprovação. Ela será concluída automaticamente quando for aprovada."
            case .userCancelled:
                feedback = "Compra cancelada. Nenhuma cobrança foi feita."
            @unknown default:
                feedback = "Não foi possível concluir a compra. Tente novamente."
            }
        } catch {
            feedback = Self.isNetworkError(error)
                ? "Sem conexão com a App Store. Verifique a internet e tente novamente."
                : "Não foi possível concluir a compra. Tente novamente."
        }
    }

    func restorePurchases() async {
        guard !isRestoringPurchase else { return }
        isRestoringPurchase = true
        defer { isRestoringPurchase = false }

        do {
            try await AppStore.sync()
            await refreshContributionStatus()
            feedback = hasContributed
                ? "Sua contribuição foi restaurada. Obrigado!"
                : "Nenhuma contribuição anterior foi encontrada."
        } catch {
            feedback = Self.isNetworkError(error)
                ? "Sem conexão com a App Store. Verifique a internet e tente novamente."
                : "Não foi possível restaurar a contribuição. Tente novamente."
        }
    }

    private func handleTransactionUpdate(_ result: VerificationResult<StoreKit.Transaction>) async {
        // Transações não verificadas não são concluídas nem liberadas.
        guard case .verified(let transaction) = result else { return }

        await transaction.finish()
        guard transaction.productID == Self.productID else { return }

        if transaction.revocationDate != nil {
            // Reembolso ou revogação: recalcula a partir das permissões atuais.
            await refreshContributionStatus()
            return
        }

        let wasContributed = hasContributed
        hasContributed = true
        if !wasContributed {
            feedback = "Obrigado por apoiar o desenvolvimento do app!"
        }
    }

    private func refreshContributionStatus() async {
        var foundContribution = false
        for await result in StoreKit.Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  transaction.productID == Self.productID,
                  transaction.revocationDate == nil else { continue }
            foundContribution = true
            break
        }
        hasContributed = foundContribution
    }

    private static func isNetworkError(_ error: Error) -> Bool {
        if let storeError = error as? StoreKitError, case .networkError = storeError {
            return true
        }
        return error is URLError
    }
}
