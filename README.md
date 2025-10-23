# Local Event Aggregator

A decentralized smart contract system for scraping, unifying, and recommending local events with personalized filtering capabilities.

## Overview

Local Event Aggregator is a blockchain-based platform built on the Stacks network using Clarity smart contracts. The system aggregates events from multiple sources (Eventbrite, Meetup, Facebook, venue websites) and provides intelligent recommendations based on user preferences, geographic proximity, and social connections.

## Architecture

The system consists of two core smart contracts:

### 1. Multi-Source Scraper Contract
Responsible for extracting and storing event data from various platforms:
- Event registration and management
- Multi-source data ingestion
- Event metadata storage (title, description, location, date, source)
- Event validation and deduplication

### 2. Recommendation Engine Contract
Handles personalized event recommendations and user preference management:
- User preference profiles (categories, distance radius, social connections)
- Event ranking algorithm based on multiple factors
- Distance-based filtering
- Social connection weighting
- Preference-based event matching

## Features

- **Multi-Source Event Aggregation**: Collect events from diverse platforms
- **Decentralized Storage**: All event data stored on-chain
- **Personalized Recommendations**: Filter events by user preferences
- **Distance-Based Filtering**: Find events within specified radius
- **Social Integration**: Prioritize events attended by connections
- **Event Validation**: Ensure data integrity and prevent duplicates
- **Privacy-Focused**: User preferences managed securely on-chain

## Smart Contract Details

### Data Structures

**Events**:
- Event ID (unique identifier)
- Title and description
- Location coordinates
- Date and time
- Source platform
- Organizer information
- Category tags

**User Preferences**:
- Preferred categories
- Maximum distance radius
- Social connection weights
- Minimum event rating threshold

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for deployment
- Node.js (for testing)

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd Local-Event-Aggregator

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Development

```bash
# Create a new contract
clarinet contract new <contract-name>

# Check contracts
clarinet check

# Open Clarinet console
clarinet console
```

## Usage

### Adding Events
Event organizers or authorized scrapers can add events to the system by calling the multi-source scraper contract with event details.

### Setting Preferences
Users configure their preferences to receive personalized event recommendations based on their interests, location, and social network.

### Getting Recommendations
The recommendation engine processes user preferences against available events and returns a ranked list of relevant events.

## Testing

```bash
# Run all tests
npm test

# Run specific test file
npm test -- multi-source-scraper.test.ts
```

## Deployment

Deploy to Stacks testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## Contributing

Contributions are welcome! Please follow these steps:
1. Fork the repository
2. Create a feature branch
3. Commit your changes
4. Push to the branch
5. Open a Pull Request

## License

MIT License - see LICENSE file for details

## Contact

For questions or support, please open an issue in the GitHub repository.

## Roadmap

- [ ] Integration with additional event sources
- [ ] Mobile application interface
- [ ] Advanced ML-based recommendations
- [ ] Community rating system
- [ ] Event check-in verification
- [ ] NFT tickets integration
