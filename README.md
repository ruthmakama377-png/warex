
## Overview

WareX is a blockchain-based warehouse management system built on the Stacks blockchain using Clarity smart contracts. It enables real-time tracking of storage capacity, tokenized warehouse spaces, and decentralized management of warehouse operations.

## Features

- **Warehouse Registration**: Register warehouses with specific capacity and location
- **Space Tokenization**: Convert warehouse capacity into tradeable tokens
- **Real-time Capacity Tracking**: Monitor available and occupied storage space
- **Inventory Management**: Track items stored in warehouse slots
- **Access Control**: Owner-based permissions for warehouse operations
- **Storage Allocation**: Rent and manage storage slots
- **Capacity Metrics**: View utilization rates and available capacity

## Smart Contract Architecture

The WareX contract provides:

1. **Warehouse Management**
   - Create and register warehouses
   - Set capacity limits
   - Track location and metadata

2. **Storage Token System**
   - Mint tokens representing storage capacity
   - Transfer storage rights between users
   - Burn tokens when capacity is released

3. **Inventory Tracking**
   - Store item details in warehouse slots
   - Track storage dates and expirations
   - Monitor item quantities and status

4. **Capacity Analytics**
   - Real-time utilization calculations
   - Available space queries
   - Occupancy statistics

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)

### Installation

```bash
# Clone or navigate to project
cd warex

# Check contract syntax
clarinet check

# Run tests
npm test
```

## Contract Usage

### Register a Warehouse

```clarity
(contract-call? .warex register-warehouse 
  "Warehouse-Alpha" 
  u10000 
  "New York, USA")
```

### Allocate Storage

```clarity
(contract-call? .warex allocate-storage 
  u1 
  u500 
  u30)
```

### Store Items

```clarity
(contract-call? .warex store-item 
  u1 
  u1 
  "Electronics" 
  u100)
```

### Check Capacity

```clarity
(contract-call? .warex get-warehouse-capacity u1)
```

## Project Structure

```
warex/
├── contracts/
│   └── warex.clar           # Main warehouse management contract
├── tests/
│   └── warex_test.ts        # Contract tests
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── docs/
│   ├── pr-description.md
│   ├── pr-title.txt
│   └── commit-message.txt
├── Clarinet.toml
├── package.json
└── README.md
```

## Technology Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Vitest

## Security Considerations

- Only warehouse owners can modify warehouse settings
- Storage allocations require sufficient available capacity
- Token transfers validated before execution
- All capacity calculations checked for overflows

## License

MIT License

## Contributing

Contributions are welcome! Please ensure all tests pass before submitting PRs.

## Support

For issues and questions, please open an issue in the repository.
