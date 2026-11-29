import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class TaskPhotos extends StatefulWidget {
  const TaskPhotos({
    super.key,
    required this.baseUrl,
    required this.token,
    required this.orderId,
    required this.taskId,
    required this.isSpecial,
    this.translate,
    this.textDirection = TextDirection.ltr,
  });

  final String baseUrl;
  final String token;
  final int orderId;
  final int taskId;
  final bool isSpecial;
  final String Function(String, String)? translate;
  final TextDirection textDirection;

  @override
  State<TaskPhotos> createState() => _TaskPhotosState();
}

class _TaskPhotosState extends State<TaskPhotos> {
  final ImagePicker picker = ImagePicker();

  String tr(String key, String original) {
    return widget.translate?.call(key, original) ?? original;
  }

  List<dynamic> photos = [];
  bool loading = true;
  bool uploading = false;
  double progress = 0;
  String? error;

  String get url =>
      '${widget.baseUrl}/orders/${widget.orderId}/${widget.isSpecial ? 'special-tasks' : 'tasks'}/${widget.taskId}/photos';
  Map<String, String> get headers => {
    'Authorization': 'Bearer ${widget.token}',
    'Accept': 'application/json',
  };

  @override
  void initState() {
    super.initState();
    loadPhotos();
  }

  Future<void> loadPhotos() async {
    try {
      final response = await http.get(Uri.parse(url), headers: headers);
      if (response.statusCode != 200) throw Exception();
      final data = jsonDecode(response.body);
      if (mounted)
        setState(() {
          photos = List<dynamic>.from(data['photos']);
          loading = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          loading = false;
          error = tr(
            'photo_load_failed',
            'Fotos konnten nicht geladen werden.',
          );
        });
    }
  }

  Future<void> choose(bool camera) async {
    if (!mounted) return;
    try {
      final List<XFile> files;
      if (camera) {
        final file = await picker.pickImage(source: ImageSource.camera);
        files = file == null ? [] : [file];
      } else {
        files = await picker.pickMultiImage();
      }
      if (files.isEmpty || !mounted) return;
      if (files.length > 10) {
        setState(
          () => error = tr(
            'photo_max_count',
            'Bitte höchstens 10 Bilder gleichzeitig auswählen.',
          ),
        );
        return;
      }
      for (final file in files) {
        if (await file.length() > 10 * 1024 * 1024) {
          if (mounted)
            setState(
              () => error = tr(
                'photo_max_size',
                'Ein Bild darf höchstens 10 MB groß sein.',
              ),
            );
          return;
        }
      }
      if (!mounted) return;
      setState(() {
        uploading = true;
        progress = 0;
        error = null;
      });
      final form = FormData();
      for (final file in files) {
        form.files.add(
          MapEntry(
            'photos[]',
            MultipartFile.fromBytes(
              await file.readAsBytes(),
              filename: file.name,
            ),
          ),
        );
      }
      if (!mounted) return;
      await Dio().post(
        url,
        data: form,
        options: Options(headers: headers),
        onSendProgress: (sent, total) {
          if (mounted && total > 0) setState(() => progress = sent / total);
        },
      );
      if (mounted) await loadPhotos();
    } catch (_) {
      if (mounted)
        setState(
          () => error = tr(
            'photo_upload_failed',
            'Fotoauswahl oder Upload fehlgeschlagen. Bitte erneut versuchen.',
          ),
        );
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (loading) const LinearProgressIndicator(),
        if (photos.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: photos
                .map(
                  (photo) => Image.network(
                    '$url/${photo['id']}',
                    headers: headers,
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(
                      width: 72,
                      height: 72,
                      child: Icon(Icons.broken_image),
                    ),
                  ),
                )
                .toList(),
          ),
        if (uploading) ...[
          LinearProgressIndicator(value: progress),
          Text(tr('photo_upload', 'Upload') + ' ${(progress * 100).round()} %'),
        ],
        if (error != null)
          Text(
            error!,
            textDirection: widget.textDirection,
            style: const TextStyle(color: Colors.red),
          ),
        if (error != null && !uploading)
          TextButton(
            onPressed: () {
              setState(() {
                error = null;
                loading = true;
              });
              loadPhotos();
            },
            child: Text(
              tr('photo_reload', 'Fotos erneut laden'),
              textDirection: widget.textDirection,
            ),
          ),
        TextButton.icon(
          onPressed: uploading
              ? null
              : () => showModalBottomSheet<void>(
                  context: context,
                  builder: (context) => SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.camera_alt),
                          title: Text(
                            tr('camera', 'Kamera'),
                            textDirection: widget.textDirection,
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            choose(true);
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.photo_library),
                          title: Text(
                            tr('select_photos', 'Bilder auswählen'),
                            textDirection: widget.textDirection,
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            choose(false);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
          icon: const Icon(Icons.add_a_photo),
          label: Text(
            tr('add_photo', 'Foto hinzufügen'),
            textDirection: widget.textDirection,
          ),
        ),
      ],
    );
  }
}
