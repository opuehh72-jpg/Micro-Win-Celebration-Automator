## Summary

This PR introduces two core smart contracts for the Micro-Win-Celebration-Automator platform, enabling users to celebrate small victories and earn achievements on the Stacks blockchain.

## Changes

### New Contracts

#### 1. `confetti-as-a-service.clar` (278 lines)

A celebration management system that allows users to trigger customizable confetti streams.

**Features:**
- Multiple celebration patterns (Classic, Rainbow, Sparkle, Cascade)
- Intensity levels from 1-5
- User preference management
- Celebration history tracking
- Statistics and metrics per user
- Global celebration counter
- Cost calculation based on intensity

**Key Functions:**
- `celebrate(intensity)` - Trigger celebration with default pattern
- `celebrate-with-pattern(intensity, pattern)` - Celebrate with custom pattern
- `set-preferences(...)` - Configure default celebration settings
- `get-user-stats(user)` - Retrieve user statistics
- `get-celebration-details(user, id)` - View specific celebration

**Data Structures:**
- User statistics (celebrations, favorite intensity, total spent)
- User preferences (default settings, visibility)
- Celebration history with timestamps
- Pattern registry with metadata

#### 2. `achievement-unlocked-registry.clar` (360 lines)

An achievement tracking system that awards badges for developer micro-wins.

**Features:**
- Achievement registration and management
- Badge unlocking mechanism
- User statistics and progress tracking
- Category-based organization (5 categories)
- Rarity levels (Common to Legendary)
- Points system
- Pre-configured default achievements

**Key Functions:**
- `register-achievement(...)` - Create new achievement (admin)
- `unlock-achievement(id)` - Unlock badge for caller
- `unlock-achievement-for-user(user, id)` - Award badge (admin)
- `has-achievement(user, id)` - Check badge ownership
- `get-user-stats(user)` - View user achievement data

**Achievement Categories:**
1. Documentation Master
2. Testing Champion
3. Debug Wizard
4. Productivity Guru
5. Team Player

**Pre-configured Achievements:**
- "RTFM Champion" - Read docs before asking
- "Testing Initiate" - Write first test
- "Bug Hunter" - Fix critical bug
- "Tab Terminator" - Close a browser tab

### Technical Details

**Architecture:**
- No cross-contract calls or trait dependencies
- Independent contract deployment
- Owner-based access control for admin functions
- Input validation with custom error codes
- Gas-optimized data structures

**Security:**
- Access control on privileged operations
- Input validation for all parameters
- Protection against duplicate unlocks
- Contract pause functionality

**Testing:**
Both contracts pass `clarinet check` with valid Clarity syntax.

## Testing

Run the following to verify:

```bash
clarinet check
```

Both contracts compile successfully with warnings for unchecked data (expected for public function parameters).

## Configuration

Updated files:
- `Clarinet.toml` - Added both contracts
- `package.json` - Project dependencies
- Test files created for both contracts

## Next Steps

- Implement comprehensive unit tests
- Add integration testing
- Deploy to testnet for validation
- Consider adding events/prints for better observability

## Notes

- Contracts use `stacks-block-height` for timestamps
- All string types use `string-ascii` for gas efficiency
- Maps use composite keys where needed for efficient lookups
- Default patterns and achievements initialized at deployment
