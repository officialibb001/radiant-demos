// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {GoodBuildContext} from "./goodbuild/GoodBuildContext.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

error AlreadySetUp();
error NotForThisWallet();
error CheckTheDetails();
error NotOpenRightNow();
error AlreadyDone();
error NothingToCollect();

abstract contract StudioApp is ReentrancyGuard, GoodBuildContext {
    using SafeERC20 for IERC20;

    IERC20 public immutable gd;
    /// The person this app belongs to: their own wallet, passed in, because GoodBuild's daily contract deploys it.
    address public publisher;
    /// G$ this app holds for people. Never more than its balance.
    uint256 public held;

    event MoneyIn(address indexed from, uint256 amount);
    event MoneyOut(address indexed to, uint256 amount);

    constructor(IERC20 gd_, address publisher_) {
        gd = gd_;
        if (publisher_ != address(0)) _start(publisher_);
    }

    /// Runs only while a pointer to the master is being created: a contract has no code until its creation ends.
    function setUp(address publisher_) external {
        if (address(this).code.length != 0 || publisher_ == address(0)) revert AlreadySetUp();
        _start(publisher_);
    }

    function _start(address publisher_) private {
        publisher = publisher_;
        _begin();
    }

    function _begin() internal virtual {}

    modifier onlyPublisher() {
        if (_msgSender() != publisher) revert NotForThisWallet();
        _;
    }

    function _take(uint256 amount) internal {
        if (amount == 0) revert CheckTheDetails();
        held += amount;
        emit MoneyIn(_msgSender(), amount);
        gd.safeTransferFrom(_msgSender(), address(this), amount);
    }

    function _give(address to, uint256 amount) internal {
        if (amount == 0) return;
        held -= amount;
        emit MoneyOut(to, amount);
        gd.safeTransfer(to, amount);
    }

    function _words(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 96) revert CheckTheDetails();
    }

    /// Longer writing: a page, a pitch, a message.
    function _long(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 280) revert CheckTheDetails();
    }

    /// Which records a page holds, newest first: the place after its newest one, and how many it has.
    function _page(uint256 count, uint256 back, uint256 size) internal pure returns (uint256 top, uint256 shown) {
        top = back > count / size ? 0 : count - back * size;
        shown = _min(top, size);
    }

    function _pages(uint256 count, uint256 size) internal pure returns (uint256) { return count == 0 ? 1 : (count + size - 1) / size; }

    function _min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }
}

contract RadiantDemosa103 is StudioApp {
    constructor(IERC20 gd_, address publisher_) StudioApp(gd_, publisher_) {}

    struct Team { uint256 id; address owner; string name; string line; string link; uint256 votes; uint256 mine; uint256 prize; bool paid; }
    struct Look { uint256 time; string title; uint256 ends; uint256 pool; uint256 voters; uint256 spent; uint256 back; bool entered; Team[] teams; }

    string public title;
    uint256 public ends;
    uint256 public pool;
    uint256 public voters;
    Team[] private teams;
    mapping(address => bool) private entered;
    mapping(address => uint256) public spentBy;
    mapping(address => uint256) public putIn;
    mapping(uint256 => mapping(address => uint256)) public votesOf;

    function openDay(string calldata title_, uint256 days_) external onlyPublisher {
        if (ends != 0) revert AlreadyDone();
        if (days_ == 0 || days_ > 30) revert CheckTheDetails();
        _words(title_);
        (title, ends) = (title_, block.timestamp + days_ * 1 days);
    }

    modifier voting() {
        if (block.timestamp >= ends) revert NotOpenRightNow();
        _;
    }

    function addPrize(uint256 amount) external voting nonReentrant {
        pool += amount;
        putIn[_msgSender()] += amount;
        _take(amount);
    }

    function enter(string calldata name, string calldata line, string calldata link) external voting {
        if (entered[_msgSender()] || teams.length == 40) revert AlreadyDone();
        _words(name);
        _words(line);
        _words(link);
        entered[_msgSender()] = true;
        Team storage team = teams.push();
        (team.id, team.owner, team.name) = (teams.length - 1, _msgSender(), name);
        (team.line, team.link) = (line, link);
    }

    /// Votes cost their square, and someone can move them until voting ends.
    function vote(uint256 id, uint256 votes) external voting {
        address me = _msgSender();
        if (id >= teams.length || teams[id].owner == me) revert CheckTheDetails();
        uint256 before = votesOf[id][me];
        if (votes > 5) revert CheckTheDetails();
        uint256 spent = spentBy[me] - before * before + votes * votes;
        if (spent > 25) revert CheckTheDetails();
        if (spentBy[me] == 0 && spent != 0) ++voters;
        if (spentBy[me] != 0 && spent == 0) --voters;
        (spentBy[me], votesOf[id][me]) = (spent, votes);
        teams[id].votes = teams[id].votes - before + votes;
    }

    /// The top three with at least one vote. Ties go to whoever entered first.
    function placeOf(uint256 id) public view returns (uint256 place) {
        if (id >= teams.length || teams[id].votes == 0) return 0;
        place = 1;
        for (uint256 i; i < teams.length; ++i) if (teams[i].votes > teams[id].votes || (teams[i].votes == teams[id].votes && i < id)) ++place;
        if (place > 3) place = 0;
    }

    function prizeOf(uint256 id) public view returns (uint256) {
        uint256 place = placeOf(id);
        return place == 0 ? 0 : pool * (place == 1 ? 50 : place == 2 ? 30 : 20) / 100;
    }

    function claimPrize(uint256 id) external nonReentrant {
        if (ends == 0 || block.timestamp < ends) revert NotOpenRightNow();
        if (id >= teams.length || teams[id].owner != _msgSender()) revert NotForThisWallet();
        uint256 out = prizeOf(id);
        if (out == 0 || teams[id].paid) revert NothingToCollect();
        teams[id].paid = true;
        _give(_msgSender(), out);
    }

    function backFor(address who) public view returns (uint256) {
        if (ends == 0 || block.timestamp < ends || putIn[who] == 0) return 0;
        uint256 placed;
        for (uint256 i; i < teams.length; ++i) if (teams[i].votes != 0) ++placed;
        return placed > 2 ? 0 : putIn[who] * (placed == 0 ? 100 : placed == 1 ? 50 : 20) / 100;
    }

    function takeBack() external nonReentrant {
        uint256 out = backFor(_msgSender());
        if (out == 0) revert NothingToCollect();
        putIn[_msgSender()] = 0;
        _give(_msgSender(), out);
    }

    function look(address user) external view returns (Look memory v) {
        v.time = block.timestamp;
        v.title = title;
        v.ends = ends;
        v.pool = pool;
        v.voters = voters;
        v.spent = spentBy[user];
        v.back = backFor(user);
        v.entered = entered[user];
        v.teams = teams;
        for (uint256 i; i < teams.length; ++i) {
            v.teams[i].mine = votesOf[i][user];
            v.teams[i].prize = prizeOf(i);
        }
    }
}
