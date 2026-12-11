extends Node
signal location_changed(area_id: String, anchor_id: String)
signal transition_started(connection_id: String)
signal transition_failed(connection_id: String, reason: String)
signal transition_finished(connection_id: String)
signal state_loaded(area_id: String)
signal saved(path: String)
signal save_failed(reason: String)
