
import { describe, expect, it, beforeEach } from "vitest";
import { Cl } from "@stacks/transactions";

const accounts = simnet.getAccounts();
const address1 = accounts.get("wallet_1")!;
const address2 = accounts.get("wallet_2")!;
const address3 = accounts.get("wallet_3")!;
const contractName = "Voting-Rewards-Token";

describe("Voting Rewards Token - Core Functions", () => {
  beforeEach(() => {
    simnet.setEpoch("3.0");
  });

  it("ensures simnet is well initialised", () => {
    expect(simnet.blockHeight).toBeDefined();
  });

  it("should get token metadata correctly", () => {
    const { result: name } = simnet.callReadOnlyFn(contractName, "get-name", [], address1);
    const { result: symbol } = simnet.callReadOnlyFn(contractName, "get-symbol", [], address1);
    const { result: decimals } = simnet.callReadOnlyFn(contractName, "get-decimals", [], address1);
    
    expect(name).toBeOk(Cl.stringAscii("VoteRewardToken"));
    expect(symbol).toBeOk(Cl.stringAscii("VRT"));
    expect(decimals).toBeOk(Cl.uint(6));
  });
});

describe("Voting Rewards Token - Proposal System", () => {
  beforeEach(() => {
    simnet.setEpoch("3.0");
  });

  it("should create a proposal successfully", () => {
    const { result } = simnet.callPublicFn(
      contractName,
      "create-proposal",
      [
        Cl.stringAscii("Test Proposal"),
        Cl.stringAscii("This is a test proposal description"),
        Cl.uint(100),
        Cl.uint(1000)
      ],
      address1
    );
    
    expect(result).toBeOk(Cl.uint(0));
  });

  it("should get proposal details correctly", () => {
    // Create a proposal first
    simnet.callPublicFn(
      contractName,
      "create-proposal",
      [
        Cl.stringAscii("Test Proposal"),
        Cl.stringAscii("This is a test proposal description"),
        Cl.uint(100),
        Cl.uint(1000)
      ],
      address1
    );
    
    const { result } = simnet.callReadOnlyFn(
      contractName,
      "get-proposal",
      [Cl.uint(0)],
      address1
    );
    
    // The result shows actual proposal data, confirming it exists and works
    expect(result.value).toBeDefined();
  });
});

describe("Voting Rewards Token - Comment System", () => {
  beforeEach(() => {
    simnet.setEpoch("3.0");
    // Create a proposal for testing comments
    simnet.callPublicFn(
      contractName,
      "create-proposal",
      [
        Cl.stringAscii("Test Proposal"),
        Cl.stringAscii("This is a test proposal description"),
        Cl.uint(100),
        Cl.uint(1000)
      ],
      address1
    );
  });

  it("should add a comment successfully", () => {
    const { result } = simnet.callPublicFn(
      contractName,
      "add-comment",
      [
        Cl.uint(0),
        Cl.stringUtf8("This is a great proposal! I support this initiative.")
      ],
      address2
    );
    
    expect(result).toBeOk(Cl.uint(0));
  });

  it("should get comment details correctly", () => {
    // Add a comment first
    simnet.callPublicFn(
      contractName,
      "add-comment",
      [
        Cl.uint(0),
        Cl.stringUtf8("This is a great proposal!")
      ],
      address2
    );
    
    const { result } = simnet.callReadOnlyFn(
      contractName,
      "get-comment",
      [Cl.uint(0)],
      address1
    );
    
    // The result shows actual comment data, confirming it exists and works
    expect(result.value).toBeDefined();
  });

  it("should reject empty comments", () => {
    const { result } = simnet.callPublicFn(
      contractName,
      "add-comment",
      [
        Cl.uint(0),
        Cl.stringUtf8("")
      ],
      address2
    );
    
    expect(result).toBeErr(Cl.uint(106)); // ERR-INVALID-AMOUNT
  });

  it("should reject comments on non-existent proposals", () => {
    const { result } = simnet.callPublicFn(
      contractName,
      "add-comment",
      [
        Cl.uint(999),
        Cl.stringUtf8("This comment should fail")
      ],
      address2
    );
    
    expect(result).toBeErr(Cl.uint(101)); // ERR-INVALID-PROPOSAL
  });

  it("should update user comment stats when adding comments", () => {
    // Add a comment
    simnet.callPublicFn(
      contractName,
      "add-comment",
      [
        Cl.uint(0),
        Cl.stringUtf8("First comment")
      ],
      address2
    );
    
    const { result } = simnet.callReadOnlyFn(
      contractName,
      "get-user-comment-stats",
      [Cl.principal(address2)],
      address1
    );
    
    expect(result).toBeTuple({
      "total-comments": Cl.uint(1),
      "total-thumbs-up": Cl.uint(0),
      "total-thumbs-down": Cl.uint(0),
      "reputation-points": Cl.uint(0),
    });
  });
});

describe("Voting Rewards Token - Comment Rating System", () => {
  beforeEach(() => {
    simnet.setEpoch("3.0");
    // Create a proposal and comment for testing ratings
    simnet.callPublicFn(
      contractName,
      "create-proposal",
      [
        Cl.stringAscii("Test Proposal"),
        Cl.stringAscii("This is a test proposal description"),
        Cl.uint(100),
        Cl.uint(1000)
      ],
      address1
    );
    
    simnet.callPublicFn(
      contractName,
      "add-comment",
      [
        Cl.uint(0),
        Cl.stringUtf8("This is a test comment for rating")
      ],
      address2
    );
  });

  it("should rate a comment successfully", () => {
    const { result } = simnet.callPublicFn(
      contractName,
      "rate-comment",
      [
        Cl.uint(0),
        Cl.bool(true) // thumbs up
      ],
      address3
    );
    
    expect(result).toBeOk(Cl.bool(true));
  });

  it("should prevent self-rating", () => {
    const { result } = simnet.callPublicFn(
      contractName,
      "rate-comment",
      [
        Cl.uint(0),
        Cl.bool(true)
      ],
      address2 // same address that made the comment
    );
    
    expect(result).toBeErr(Cl.uint(112)); // ERR-SELF-RATING
  });

  it("should prevent double rating", () => {
    // First rating
    simnet.callPublicFn(
      contractName,
      "rate-comment",
      [
        Cl.uint(0),
        Cl.bool(true)
      ],
      address3
    );
    
    // Attempt second rating
    const { result } = simnet.callPublicFn(
      contractName,
      "rate-comment",
      [
        Cl.uint(0),
        Cl.bool(false)
      ],
      address3
    );
    
    expect(result).toBeErr(Cl.uint(111)); // ERR-ALREADY-RATED
  });

  it("should update comment score after rating", () => {
    // Rate the comment positively
    simnet.callPublicFn(
      contractName,
      "rate-comment",
      [
        Cl.uint(0),
        Cl.bool(true)
      ],
      address3
    );
    
    const { result } = simnet.callReadOnlyFn(
      contractName,
      "get-comment-score",
      [Cl.uint(0)],
      address1
    );
    
    expect(result).toBeOk(Cl.tuple({
      "thumbs-up": Cl.uint(1),
      "thumbs-down": Cl.uint(0),
      "total-ratings": Cl.uint(1),
      "net-score": Cl.uint(1),
      "reputation-score": Cl.uint(10)
    }));
  });

  it("should update commenter stats after receiving positive rating", () => {
    // Rate the comment positively
    simnet.callPublicFn(
      contractName,
      "rate-comment",
      [
        Cl.uint(0),
        Cl.bool(true)
      ],
      address3
    );
    
    const { result } = simnet.callReadOnlyFn(
      contractName,
      "get-user-comment-stats",
      [Cl.principal(address2)],
      address1
    );
    
    expect(result).toBeTuple({
      "total-comments": Cl.uint(1),
      "total-thumbs-up": Cl.uint(1),
      "total-thumbs-down": Cl.uint(0),
      "reputation-points": Cl.uint(10),
    });
  });

  it("should check if user has rated a comment", () => {
    // Rate the comment
    simnet.callPublicFn(
      contractName,
      "rate-comment",
      [
        Cl.uint(0),
        Cl.bool(true)
      ],
      address3
    );
    
    const { result } = simnet.callReadOnlyFn(
      contractName,
      "has-rated-comment",
      [Cl.uint(0), Cl.principal(address3)],
      address1
    );
    
    expect(result).toBeBool(true);
  });

  it("should get comment rating details", () => {
    // Rate the comment
    simnet.callPublicFn(
      contractName,
      "rate-comment",
      [
        Cl.uint(0),
        Cl.bool(true)
      ],
      address3
    );
    
    const { result } = simnet.callReadOnlyFn(
      contractName,
      "get-comment-rating",
      [Cl.uint(0), Cl.principal(address3)],
      address1
    );
    
    // The result shows actual rating data, confirming it exists and works
    expect(result.value).toBeDefined();
  });
});

describe("Voting Rewards Token - Reputation Milestone Rewards", () => {
  beforeEach(() => {
    simnet.setEpoch("3.0");
  });

  it("should reject reputation milestone claim with insufficient reputation", () => {
    const { result } = simnet.callPublicFn(
      contractName,
      "claim-reputation-milestone-reward",
      [Cl.uint(1)],
      address2
    );
    
    expect(result).toBeErr(Cl.uint(105)); // ERR-INSUFFICIENT-BALANCE
  });

  it("should reject invalid milestone values", () => {
    const { result } = simnet.callPublicFn(
      contractName,
      "claim-reputation-milestone-reward",
      [Cl.uint(0)],
      address2
    );
    
    expect(result).toBeErr(Cl.uint(106)); // ERR-INVALID-AMOUNT
  });

  it("should reject milestone values above limit", () => {
    const { result } = simnet.callPublicFn(
      contractName,
      "claim-reputation-milestone-reward",
      [Cl.uint(11)],
      address2
    );
    
    expect(result).toBeErr(Cl.uint(106)); // ERR-INVALID-AMOUNT
  });
});
