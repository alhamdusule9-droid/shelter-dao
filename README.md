## Overview

ShelterDAO is a blockchain-based emergency housing coordination system built on the Stacks blockchain using Clarity smart contracts. This system enables transparent, verifiable management of emergency shelter resources during crisis situations, natural disasters, or humanitarian emergencies.

## Core Features

### Shelter Registry
- Register emergency housing facilities with capacity, location, and amenities
- Track real-time availability of beds and resources
- Categorize shelters by type (temporary, long-term, medical, family)
- Enable/disable shelter facilities based on operational status

### Resource Allocation
- Assign individuals or families to available shelter spaces
- Track occupancy rates and capacity utilization
- Manage check-in and check-out processes
- Priority-based allocation for vulnerable populations

### Supply Management
- Track essential supplies (food, water, medicine, blankets)
- Record supply donations and distributions
- Monitor inventory levels per shelter
- Alert when supplies fall below critical thresholds

### Coordinator Roles
- Multi-level access control (admin, coordinator, shelter-manager)
- Decentralized governance for operational decisions
- Transparent audit trail of all actions
- Emergency override capabilities for crisis response

### Reporting & Transparency
- Public visibility of shelter availability
- Donation tracking and verification
- Occupancy statistics and utilization reports
- Immutable record of all transactions

## Technical Architecture

- **Language**: Clarity (version 2.0)
- **Blockchain**: Stacks
- **Testing Framework**: Clarinet
- **Development Tool**: Clarinet CLI

## Contract Structure

The system consists of a single comprehensive smart contract:
- `shelter-coordination.clar` - Main contract handling all shelter operations

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm

### Installation

```bash
# Clone or navigate to project
cd shelter-dao

# Check contract syntax
clarinet check

# Run tests
npm test
```

## Usage

### Registering a Shelter

Coordinators can register new emergency shelters with capacity and facility details.

### Allocating Shelter Space

Assign evacuees to available shelters based on needs and availability.

### Managing Supplies

Track donations, distributions, and current inventory levels across all facilities.

### Querying Availability

Anyone can query current shelter availability and resource status.

## Security Considerations

- Role-based access control prevents unauthorized modifications
- All state changes are recorded on-chain for auditability
- Emergency functions require elevated permissions
- Supply tracking prevents double-counting and fraud

## Contributing

This is an open-source humanitarian project. Contributions are welcome.

## License

MIT License

## Contact

For emergency coordination support or technical questions, please refer to the documentation in the `/docs` directory.

---

Built with Clarity on Stacks blockchain for transparent, verifiable emergency response coordination.
