# SPDX-License-Identifier: GPL-3.0-or-later
class_name NoteWorkspaceContract
extends RefCounted

# Shared workspace constraints. Presentation state and Board persistence both use
# this contract without coupling the general Notes UX to NotePortalStore.
const MAX_TABS: int = 12
