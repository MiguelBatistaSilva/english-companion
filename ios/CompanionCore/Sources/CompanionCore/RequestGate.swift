/// Garante que só a resposta da solicitação mais recente seja exibida.
public struct RequestGate: Sendable {
    public struct Ticket: Equatable, Sendable {
        fileprivate let revision: Int
    }

    private var revision = 0

    public init() {}

    /// Abre uma nova solicitação e invalida as anteriores.
    public mutating func open() -> Ticket {
        revision += 1
        return Ticket(revision: revision)
    }

    /// Invalida tudo que está pendente, por exemplo quando o texto muda.
    public mutating func invalidate() {
        revision += 1
    }

    public func accepts(_ ticket: Ticket) -> Bool {
        ticket.revision == revision
    }
}
