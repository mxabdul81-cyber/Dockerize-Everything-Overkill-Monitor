# Dockerize-Everything-Overkill-Monitor

A Clarity smart contract system that tracks your journey from 'simple script' to 12-service docker-compose with orchestration. This project monitors Docker complexity metrics and helps developers understand when their containerization strategy has gone from practical to overkill.

## Overview

This system provides two core smart contracts that work together to monitor and analyze Docker-related development patterns:

1. **dockerfile-layer-count-absurdity-metric**: Measures when your Docker image went from 50MB to 2.3GB by installing 'a few tools'
2. **localhost-port-exhaustion-predictor**: Counts microservices running locally that crash your laptop fans into jet engine mode

## Features

### Dockerfile Layer Count Absurdity Metric
- Track Docker image sizes over time
- Monitor layer count growth
- Record build metadata and timestamps
- Calculate size inflation rates
- Generate alerts for excessive image bloat

### Localhost Port Exhaustion Predictor
- Monitor running microservices
- Track port allocations
- Predict system resource exhaustion
- Alert on excessive service counts
- Calculate performance impact scores

## Smart Contract Architecture

### Data Structures
- **Image Records**: Store Dockerfile metrics including size, layers, and build timestamps
- **Service Records**: Track microservice deployments with port allocations and resource usage
- **User Profiles**: Maintain developer statistics and historical data
- **Alert System**: Configurable thresholds for monitoring and notifications

### Core Functions
- Image registration and tracking
- Service deployment monitoring
- Statistical analysis and reporting
- Threshold management
- Historical data queries

## Use Cases

1. **Development Teams**: Monitor Docker complexity across projects
2. **DevOps Engineers**: Track infrastructure bloat and optimization opportunities
3. **Technical Leads**: Assess architectural decisions and their impact
4. **Individual Developers**: Understand personal containerization patterns

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm (for testing)
- Basic understanding of Clarity smart contracts

### Installation

```bash
git clone <repository-url>
cd Dockerize-Everything-Overkill-Monitor
clarinet check
```

### Running Tests

```bash
npm test
```

### Deployment

Deploy to testnet:
```bash
clarinet console
```

## Smart Contract Interactions

### Recording a Docker Image
Submit image metrics including size, layer count, and build information to track over time.

### Registering a Microservice
Record new microservice deployments with port allocations and resource requirements.

### Querying Statistics
Retrieve historical data, calculate trends, and generate reports on Docker usage patterns.

### Setting Alerts
Configure custom thresholds for size limits, service counts, and resource usage.

## Technical Details

### Storage Model
- Uses Clarity maps for efficient key-value storage
- Implements principal-based access control
- Maintains immutable audit trails
- Supports pagination for large datasets

### Security Features
- Caller verification on all mutations
- Input validation and sanitization
- Protected administrative functions
- Read-only data access for queries

## Project Structure

```
Dockerize-Everything-Overkill-Monitor/
├── contracts/
│   ├── dockerfile-layer-count-absurdity-metric.clar
│   └── localhost-port-exhaustion-predictor.clar
├── tests/
│   ├── dockerfile-layer-count-absurdity-metric.test.ts
│   └── localhost-port-exhaustion-predictor.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Contributing

Contributions are welcome! Please follow these guidelines:
1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet check`
5. Submit a pull request

## License

MIT License - feel free to use this project for learning and development.

## Acknowledgments

Built with Clarinet and Clarity for the Stacks blockchain ecosystem.

## Contact

For questions, issues, or suggestions, please open an issue on GitHub.

---

**Remember**: If your laptop sounds like a jet engine when running your Docker stack locally, it might be time to rethink your architecture! 🚀
