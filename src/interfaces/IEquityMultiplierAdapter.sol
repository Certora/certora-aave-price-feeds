// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.0;

interface IEquityMultiplierAdapter {
  /**
   * @notice Parameters to create adapter
   * @param authority Aave v4 AccessManager
   * @param shareFeed Chainlink share-only price feed
   * @param issuerModule Reads the issuer's multiplier and flag
   * @param token Tokenized equity
   * @param maxStep Largest dividend step a gate can open, 18 decimals, 0 for non-payers
   * @param description Description of the adapter
   */
  struct EquityMultiplierAdapterParams {
    address authority;
    address shareFeed;
    address issuerModule;
    address token;
    uint256 maxStep;
    string description;
  }

  /**
   * @notice A dividend gate
   * @param step Largest rise of m over A the gate admits, 18 decimals
   * @param openedAt When the gate opened, kept after it closes for the gap check
   * @param expiresAt When anyone may close it, 0 when closed
   */
  struct Gate {
    uint256 step;
    uint256 openedAt;
    uint256 expiresAt;
  }

  /**
   * @notice A split hold. It lasts until released, cancelled or overridden
   * @param at Hold start, 0 when none
   * @param releaseAfter Earliest release time
   * @param k Expected split ratio, m = A × k at release, 18 decimals
   * @param heldShare Share price cached at the hold start, 0 until snapshotted
   */
  struct Hold {
    uint256 at;
    uint256 releaseAfter;
    uint256 k;
    uint256 heldShare;
  }

  /// @notice A changed from oldAccepted to newAccepted
  event AcceptedUpdated(uint256 oldAccepted, uint256 newAccepted);
  /// @notice A dividend gate opened, admitting m up to A × (1 + step) until closed
  event GateOpened(uint256 step, uint256 expiresAt);
  /// @notice The gate closed, with A now at accepted
  event GateClosed(uint256 accepted);
  /// @notice A hold was scheduled or started from `at`, releasable from releaseAfter once m = A × k
  event HoldScheduled(uint256 at, uint256 releaseAfter, uint256 k);
  /// @notice The held share price was cached
  event HoldSnapshotted(uint256 heldShare);
  /// @notice The hold ended with A = accepted
  event HoldReleased(uint256 accepted);
  /// @notice The Council cancelled the hold, A unchanged
  event HoldCancelled();

  /// @notice A constructor address is zero
  error ZeroAddress();
  /// @notice The issuer's multiplier is zero at deploy
  error InvalidMultiplier();
  /// @notice The share feed returned zero or less
  error InvalidSharePrice();
  /// @notice Gate step, expiry or max step out of bounds
  error InvalidGate();
  /// @notice Hold times or k out of bounds
  error InvalidHold();
  /// @notice The issuer flag is on
  error IssuerFlagged();
  /// @notice hold() called with the flag off and m inside the step
  error HoldNotTriggered();
  /// @notice The issuer module reverted or returned m = 0
  error IssuerUnreadable();
  /// @notice A gate is already open
  error GateAlreadyOpen();
  /// @notice Less than MIN_GATE_GAP since the last gate opened
  error GateTooSoon();
  /// @notice No gate is open
  error NoGate();
  /// @notice A hold is already scheduled or in force
  error HoldAlreadyScheduled();
  /// @notice No hold is scheduled
  error NoHold();
  /// @notice The hold has not started, or its release time has not passed
  error TooEarly();
  /// @notice The held share price is already cached
  error AlreadySnapshotted();
  /// @notice No share round at or before the hold start in the current feed phase
  error HeldShareUnavailable();
  /// @notice At release, m is not A × k within tolerance and one dividend step
  error MultiplierMismatch(uint256 m, uint256 expected);
  /// @notice At release, share × m is more than the release band away from the held price
  error PriceOutsideBand(uint256 newPrice, uint256 heldPrice);

  /// @notice Share price × A, or the held share price × A during a hold
  function latestAnswer() external view returns (int256);

  function decimals() external view returns (uint8);

  function description() external view returns (string memory);

  /// @notice A, or m if it passes the open gate
  function accepted() external view returns (uint256);

  /// @notice Whether a hold is in force, and whether the last one was released
  function holdStatus() external view returns (bool holding, bool released);

  function issuerModule() external view returns (address);

  /// @notice Opens a dividend gate: accepts A < m ≤ A × (1 + step) until closed. Not while a hold is scheduled
  function openGate(uint256 step, uint64 expiresAt) external;

  /// @notice Closes the gate and saves A = m if it passes. Anyone after expiry
  function closeGate() external;

  /// @notice Schedules a split hold from `at`, released from `releaseAfter` once m = A × k. Not while a gate is open
  function scheduleHold(uint64 at, uint64 releaseAfter, uint256 k) external;

  /// @notice Starts a hold now, or brings a scheduled one forward, while the issuer flag is on or
  /// m is outside [A, A × (1 + MAX_STEP)]
  function hold() external;

  /// @notice Caches the held share price, the last share round at or before the hold start. Anyone
  function snapshotHold() external;

  /// @notice Ends the hold, closes any open gate and saves A = m once the release checks pass. Anyone
  function release() external;

  /// @notice Cancels the hold, A unchanged. Council
  function cancelHold() external;

  /// @notice Saves A = m, ends any hold and gate. Council
  function overrideRelease() external;
}
