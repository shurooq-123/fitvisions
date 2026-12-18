import '../services/account_archive.dart';
import '../services/app_language.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'clothing_library.dart';

class SavedImage extends StatefulWidget {
  const SavedImage(this.path,
      {super.key, this.width, this.height, this.fit = BoxFit.contain});
  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;
  @override
  State<SavedImage> createState() => _SavedImageState();
}

class _SavedImageState extends State<SavedImage> {
  Future<Uint8List?>? image;
  // FV | Load the saved image
  void load() {
    image = widget.path.startsWith(AccountArchive.prefix)
        ? AccountArchive.read(widget.path)
        : widget.path.startsWith('gs://')
            ? FirebaseStorage.instance
                .refFromURL(widget.path)
                .getData(5 * 1024 * 1024)
            : null;
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant SavedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) load();
  }

  // FV | Show a missing image notice
  Widget missing() =>
      const Center(child: AppText('Image unavailable. Select it again.'));
  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    if (clothingTemplates.containsKey(widget.path)) {
      return Image.asset(widget.path,
          width: widget.width, height: widget.height, fit: widget.fit);
    }
    if (image == null) {
      return Image.file(File(widget.path),
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          errorBuilder: (_, __, ___) => missing());
    }
    return FutureBuilder<Uint8List?>(
        future: image,
        builder: (context, snapshot) {
          if (snapshot.hasError) return missing();
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data == null) return missing();
          return Image.memory(snapshot.data!,
              width: widget.width,
              height: widget.height,
              fit: widget.fit,
              errorBuilder: (_, __, ___) => missing());
        });
  }
}
