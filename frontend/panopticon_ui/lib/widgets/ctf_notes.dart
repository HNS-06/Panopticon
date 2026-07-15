import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../panopticon_state.dart';

class CtfNotesTab extends StatefulWidget {
  const CtfNotesTab({Key? key}) : super(key: key);

  @override
  State<CtfNotesTab> createState() => _CtfNotesTabState();
}

class _CtfNotesTabState extends State<CtfNotesTab> {
  final _targetController = TextEditingController();
  final _categoryController = TextEditingController();
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();
  bool _isAdding = false;

  void _submitNote(PanopticonState state) async {
    final target = _targetController.text.trim();
    final category = _categoryController.text.trim();
    final title = _titleController.text.trim();
    final notes = _notesController.text.trim();

    if (target.isEmpty || category.isEmpty || title.isEmpty || notes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Error: All fields are required to log notes.")),
      );
      return;
    }

    await state.addCtfNote(target, category, title, notes);
    
    // Clear and toggle panel
    _targetController.clear();
    _categoryController.clear();
    _titleController.clear();
    _notesController.clear();

    setState(() {
      _isAdding = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<PanopticonState>(context);
    final notes = state.ctfNotes;

    return Container(
      color: const Color(0xFF030303),
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Ribbon
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "CTF & LAB WORKSPACE (ISOLATED)",
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFFFB300),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _isAdding = !_isAdding;
                  });
                },
                icon: Icon(_isAdding ? Icons.close : Icons.add_box, size: 16),
                label: Text(
                  _isAdding ? "CLOSE PANEL" : "NEW LOG ENTRY",
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF030303),
                  foregroundColor: const Color(0xFFFFB300),
                  side: const BorderSide(color: Color(0xFFFFB300), width: 1.0),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2.0)),
                ),
              ),
            ],
          ),
          const Divider(color: Color(0xFFFFB300), thickness: 1.5, height: 24),

          // Add notes form or list view
          Expanded(
            child: _isAdding
                ? _buildAddNoteForm(context, state)
                : _buildNotesList(context, notes),
          ),
        ],
      ),
    );
  }

  Widget _buildAddNoteForm(BuildContext context, PanopticonState state) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _targetController,
                  decoration: const InputDecoration(
                    labelText: "TARGET HOSTNAME / IP",
                    hintText: "e.g., TryHackMe - Kenobi",
                  ),
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: TextField(
                  controller: _categoryController,
                  decoration: const InputDecoration(
                    labelText: "EXPLOIT/LAB CATEGORY",
                    hintText: "e.g., SMB / SUID / ActiveDirectory",
                  ),
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(
              labelText: "LOG MODULE TITLE",
              hintText: "e.g., Privilege Escalation via path manipulation",
            ),
            style: const TextStyle(fontFamily: 'monospace'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _notesController,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: "LAB COMMAND LOGS & NOTES",
              hintText: "Paste commands, tools output, and step-by-step walk-throughs...",
            ),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => _submitNote(state),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF030303),
              foregroundColor: const Color(0xFFFFB300),
              side: const BorderSide(color: Color(0xFFFFB300), width: 1.5),
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2.0)),
            ),
            child: const Text(
              "COMMIT NOTE TO BASELINE",
              style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotesList(BuildContext context, List<CtfNote> notesList) {
    if (notesList.isEmpty) {
      return const Center(
        child: Text(
          "No CTF progress notes cataloged.\nClick 'NEW LOG ENTRY' above to document your lab targets.",
          style: TextStyle(fontFamily: 'monospace', fontSize: 12, color: Colors.grey),
          textAlign: TextAlign.center,
        ),
      );
    }

    return ListView.builder(
      itemCount: notesList.length,
      physics: const BouncingScrollPhysics(),
      itemBuilder: (context, index) {
        final note = notesList[index];
        final cleanDate = note.dateAdded.replaceRange(16, null, "").replaceFirst("T", " ");

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: const Color(0xFF0A0A0A),
            border: Border.all(color: const Color(0xFFFFB300).withOpacity(0.4), width: 1.0),
            borderRadius: BorderRadius.circular(2.0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Note Header
              Container(
                color: const Color(0xFFFFB300).withOpacity(0.08),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      note.targetName,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFFFB300),
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      cleanDate,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: Colors.grey),
                    )
                  ],
                ),
              ),
              
              // Note Body
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          color: const Color(0xFFFFB300),
                          child: Text(
                            note.category.toUpperCase(),
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 9, color: Colors.black, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            note.title,
                            style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                    const Divider(color: Color(0xFF222222), height: 16),
                    Text(
                      note.notes,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.white70),
                    ),
                  ],
                ),
              )
            ],
          ),
        );
      },
    );
  }
}
