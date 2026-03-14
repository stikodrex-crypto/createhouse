CreateHouse is a blockchain-based platform that enables communities to fund and manage creative retreats for artists through decentralized governance. Artists can apply for residency programs, and DAO members collectively decide which proposals receive funding.

## Overview

CreateHouse transforms the traditional artist residency model by introducing transparency, community governance, and programmable funding mechanisms. The platform allows token holders to participate in selecting artists, allocating budgets, and tracking the outcomes of funded residencies.

## Core Features

### Residency Applications
Artists submit detailed proposals including their creative vision, required budget, duration, location preferences, and expected deliverables. Each application is stored on-chain with IPFS metadata links for portfolios and project descriptions.

### Governance & Voting
Token holders vote on submitted applications using a weighted voting system based on their token holdings. Proposals require a minimum quorum and approval threshold to pass. Voting periods are configurable and time-bound.

### Treasury Management
The DAO treasury collects and manages STX contributions. Funds are automatically distributed to approved artists according to milestone schedules. The contract ensures transparent allocation and prevents unauthorized withdrawals.

### Milestone Tracking
Funded residencies are tracked through milestone completion. Artists must submit proof of work for each milestone before receiving subsequent funding tranches. This ensures accountability and progress verification.

### Reputation System
Artists and voters accumulate reputation scores based on successful completions and participation. Higher reputation influences future proposal visibility and voting weight adjustments.

## Technical Architecture

The smart contract is built with Clarity on the Stacks blockchain, ensuring security through predictable execution and native Bitcoin settlement. All state transitions are atomic, and funds are held in the contract until proper authorization.

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts
- STX wallet for testing

### Installation
```bash
cd createhouse
clarinet check
clarinet test
```

### Configuration
Modify `Clarinet.toml` to adjust network settings and deployment parameters.

## Usage

1. **Submit Proposal**: Artists call the application function with required parameters
2. **Community Review**: Token holders evaluate proposals during the review period
3. **Vote**: Members cast votes before the deadline
4. **Fund Release**: Approved residencies receive initial funding
5. **Milestone Completion**: Artists submit work and receive remaining funds

## Security Considerations

- All fund transfers require multi-step verification
- Voting periods are immutable once started
- Treasury access is restricted to contract functions only
- Proposal validation prevents spam and malicious submissions

## Future Enhancements

- Multi-signature emergency controls
- Integration with creative NFT marketplaces
- Cross-chain bridge for broader participation
- Alumni network and mentorship features

## License

MIT License - Open source for the creative community
