# 🗳️ Voting Rewards Token (VRT)

A Stacks blockchain smart contract that incentivizes democratic participation by rewarding users with tokens for voting on proposals.

## 🌟 Features

- 🎫 **Token Rewards**: Earn VRT tokens for participating in votes
- 📊 **Proposal System**: Create and manage voting proposals with custom durations
- 🏆 **Milestone Rewards**: Bonus tokens for reaching voting milestones  
- 👑 **Governance Controls**: Owner functions for token management
- ⏰ **Time-Based Voting**: Proposals with start/end block heights
- 🔒 **Secure Voting**: One vote per user per proposal

## 🚀 Quick Start

### Creating a Proposal
```clarity
(contract-call? .Voting-Rewards-Token create-proposal 
  "Proposal Title" 
  "Detailed description of what we're voting on"
  u1440    ;; Duration in blocks (~10 days)
  u1000000 ;; Reward per vote (1 VRT with 6 decimals)
)
```

### Voting on a Proposal
```clarity
(contract-call? .Voting-Rewards-Token vote 
  u0   ;; Proposal ID
  true ;; Vote: true for YES, false for NO
)
```

### Checking Your Token Balance
```clarity
(contract-call? .Voting-Rewards-Token get-balance tx-sender)
```

## 📋 Contract Functions

### 🔍 Read-Only Functions
- `get-proposal(proposal-id)` - Get proposal details
- `get-vote(proposal-id, voter)` - Check user's vote on proposal
- `get-balance(user)` - Check token balance
- `get-user-vote-count(user)` - Get total votes by user
- `is-proposal-active(proposal-id)` - Check if proposal is currently active
- `get-proposal-results(proposal-id)` - Get vote tallies and winner

### ✏️ Public Functions
- `create-proposal(title, description, duration, reward-per-vote)` - Create new voting proposal
- `vote(proposal-id, vote-choice)` - Cast vote and earn rewards
- `finalize-proposal(proposal-id)` - Mark proposal as complete after end block
- `claim-voting-milestone-reward(milestone)` - Claim bonus for voting milestones
- `transfer(amount, sender, recipient, memo)` - Transfer tokens between users

### 👨‍💼 Owner Functions
- `mint-tokens(amount, recipient)` - Mint new tokens
- `distribute-bonus-rewards(proposal-id, bonus-amount)` - Extra rewards for completed proposals
- `emergency-pause(proposal-id)` - Pause a proposal if needed
- `set-token-metadata(new-name, new-symbol)` - Update token information

## 💰 Token Details
- **Name**: VoteRewardToken
- **Symbol**: VRT  
- **Decimals**: 6
- **Type**: SIP-010 Fungible Token

## 🎯 Reward System

### 🗳️ Voting Rewards
- Earn tokens immediately when voting on proposals
- Reward amount set by proposal creator
- No double voting allowed per proposal

### 🏅 Milestone Rewards
- Bonus tokens for reaching voting participation milestones
- Reward formula: `milestone * 1,000,000` tokens
- Call `claim-voting-milestone-reward(milestone-number)` to claim

## 📊 Usage Examples

### Example Workflow
1. **Deploy Contract**: Contract owner deploys and mints initial token supply
2. **Create Proposal**: Anyone can create a proposal with reward parameters
3. **Community Votes**: Users vote YES/NO and automatically receive reward tokens
4. **Proposal Ends**: After duration expires, proposal can be finalized
5. **Bonus Distribution**: Owner can distribute additional rewards to voters

### Voting Lifecycle
```
[Create Proposal] → [Active Voting Period] → [Proposal Ends] → [Finalized] → [Bonus Rewards]
```

## 🛠️ Development

### Prerequisites
- [Clarinet](https://docs.hiro.so/stacks/clarinet) installed
- Stacks wallet for testing

### Testing
```bash
clarinet check                    # Verify contract syntax
clarinet console                  # Interactive testing environment
npm test                         # Run TypeScript tests
```

### Deployment
```bash
clarinet integrate               # Local testnet integration
clarinet deploy                  # Deploy to testnet/mainnet
```

## 🔒 Security Features

- ✅ Owner-only functions for critical operations
- ✅ Proposal validation and state management  
- ✅ One vote per user enforcement
- ✅ Block height-based time controls
- ✅ Balance checks for token operations

## 📈 Gas Optimization
The contract is optimized for:
- Minimal storage reads/writes per transaction
- Efficient data structures using maps
- Simple arithmetic operations for rewards


## 📜 License
MIT License - see LICENSE file for details

---
*Built with ❤️ on Stacks blockchain*
