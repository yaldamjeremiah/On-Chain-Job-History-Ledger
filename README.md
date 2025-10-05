# 📋 On-Chain Job History Ledger

A decentralized job history tracking system built on Stacks blockchain that allows workers and employers to maintain verifiable employment records across different platforms.

## 🚀 Features

- **👤 User Profiles**: Create and manage worker profiles with job statistics
- **🏢 Employer Profiles**: Company profiles for job posting and verification
- **📝 Job Records**: Immutable job history with ratings and skills tracking
- **✅ Verification System**: Multi-level verification for jobs and profiles
- **📊 Platform Analytics**: Track statistics across different job platforms
- **🔒 Decentralized**: All data stored on-chain for transparency and permanence

## 🛠 Contract Functions

### Profile Management
- `create-user-profile()` - Create a new worker profile
- `create-employer-profile(company-name)` - Create a new employer profile
- `verify-user(user)` - Verify a user profile (owner only)
- `verify-employer(employer)` - Verify an employer profile (owner only)

### Job Management
- `add-job-record(worker, title, platform, start-date, end-date, salary, rating, skills)` - Add a new job record
- `verify-job-record(job-id, verification-type)` - Verify a job record

### Data Retrieval
- `get-user-profile(user)` - Get user profile data
- `get-employer-profile(employer)` - Get employer profile data
- `get-job-record(job-id)` - Get specific job record
- `get-platform-stats(platform)` - Get platform statistics
- `get-user-job-count(user)` - Get total jobs for a user
- `get-user-average-rating(user)` - Get average rating for a user
- `get-user-total-earnings(user)` - Get total earnings for a user

## 📋 Usage Examples

### Creating Profiles

```clarity
;; Create worker profile
(contract-call? .job-history-ledger create-user-profile)

;; Create employer profile
(contract-call? .job-history-ledger create-employer-profile "Tech Corp Inc")
```

### Adding Job Records

```clarity
;; Add a job record
(contract-call? .job-history-ledger add-job-record
  'SP1234...WORKER
  "Senior Developer"
  "TechJobs"
  u1640995200  ;; start date (timestamp)
  u1672531200  ;; end date (timestamp)
  u75000       ;; salary
  u5           ;; rating (1-5)
  (list "JavaScript" "React" "Node.js")
)
```

### Verifying Records

```clarity
;; Verify a job record
(contract-call? .job-history-ledger verify-job-record u1 "employer-verified")
```

## 🔧 Development Setup

1. Install Clarinet
2. Clone this repository
3. Deploy the contract:

```bash
clarinet deploy
```

4. Run tests:

```bash
clarinet test
```

## 📊 Data Structure

### User Profile
- Total jobs completed
- Average rating received
- Total earnings
- Verification status
- Creation timestamp

### Job Record
- Worker and employer principals
- Job title and platform
- Duration and compensation
- Rating and skills
- Verification status

### Employer Profile
- Company information
- Jobs posted statistics
- Average ratings given
- Verification status

## 🔐 Security Features

- **Input Validation**: All inputs are validated for correctness
- **Access Control**: Only authorized users can perform specific actions
- **Immutable Records**: Job history cannot be altered once created
- **Verification System**: Multi-layer verification for authenticity

## 🌟 Benefits

- **🔍 Transparency**: All job history is publicly verifiable
- **🛡 Trust**: Verified records build credibility
- **📈 Career Growth**: Track professional development over time
- **🌐 Cross-Platform**: Works across different job platforms
- **💼 Employer Benefits**: Access to verified talent pool

## 📝 License

MIT License - feel free to use and modify as needed!

## 🤝 Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues for improvements.
```

**Git Commit Message:**
```
feat: implement on-chain job history ledger MVP with user profiles and verification system
```

**GitHub Pull Request Title:**
```
🚀 Add On-Chain Job History Ledger MVP
```

**GitHub Pull Request Description:**
```
## 📋 Summary
This PR introduces a complete MVP for an on-chain job history ledger that enables workers and employers to maintain verifiable employment records on the Stacks blockchain.

## ✨ Features Added
- **User & Employer Profiles**: Complete profile management system
- **Job Record Tracking**: Immutable job history with ratings and skills
- **Verification System**: Multi-level verification for authenticity
- **Platform Analytics**: Statistics tracking across job platforms
