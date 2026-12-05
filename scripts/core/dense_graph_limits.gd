# SPDX-License-Identifier: GPL-3.0-or-later
class_name DenseGraphLimits
extends RefCounted

# Shared safety budgets for dense graph projections. Domain stores may contain
# more relations than a single view can render; every dense projection clamps at
# this boundary before allocating packed render arrays.
const MAX_NODES: int = 20000
const MAX_EDGES: int = 120000
