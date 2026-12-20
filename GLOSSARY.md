# Glossary

## Development workflow

| Term | Meaning |
| --- | --- |
| **Development ticket** | A change that can be picked up, put aside, and resumed independently of another change in the same repository. It need not be a ticket in the local OMP tracker. |
| **Worktree** | A working copy of a repository with its own checked-out files. Two tickets can have different edits to the same path at the same time. |
| **Terminal session** | A group of terminals the user can leave and return to together, such as the editor, shell, and agent for one ticket. |
| **Terminal tab** | One place to work within a terminal session, such as a shell, an editor, or an agent. |
| **Agent session** | A conversation with an agent. It can take place in a browser or a terminal. Starting a conversation does not by itself start a new development ticket. |
| **Local service** | A program kept running on the Mac for use across work sessions, independently of any one ticket. |
| **Setup profile** | The tools needed for one optional workflow that can be installed and checked independently. |
| **Worktree retirement** | Releasing a ticket checkout after verifying its integration and preserving any unique work. The branch can remain available. |
| **Code lookup** | Finding the relevant code from a clue such as a method name or configuration key, without knowing the file in advance. |
| **Buffer** | An open document in the editor. Switching away leaves its edits available when the user returns. |
| **Ancestor directory** | A directory above the current one on the path shown by the shell. It can be several levels up, even if the user has never stopped there. |
| **Learned directory** | A previously visited directory remembered for future jumps. It may belong to another project or worktree. |
| **Shell completion** | Filling in the current word using candidates appropriate to its position, such as a path, subcommand, or option. |
| **History suggestion** | The rest of a previous command offered after typing its beginning. Accepting it fills the line for review. |

## Parallel OMP work

Language for local agent work and its completion evidence.

### Language

**Job**:
An authorized outcome with a particular repository, target branch, and acceptance criteria.

**Campaign**:
The coordinated execution of related tickets that deliver one job.

**Ticket**:
A self-contained piece of a job with explicit dependencies and acceptance criteria.

**Attempt**:
One execution of a worker assignment against a recorded starting point.

**Candidate**:
A recorded revision proposed for verification and review.

**Ready**:
A candidate whose required current validation and reviews pass with no unresolved blocking findings.
_Avoid_: done, ready-for-agent

**Blocked**:
Work that cannot progress within its current authorization, access, or repair budget and has a recorded reason.

**Integration branch**:
The branch where accepted related tickets are combined for a job.
