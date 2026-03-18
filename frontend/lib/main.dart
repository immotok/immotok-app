import 'dart:convert';
import 'dart:ui_web' as ui;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';
import 'dart:typed_data';
import 'package:url_launcher/url_launcher.dart';

// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: LoginPage(),
    );
  }
}

class FeedPage extends StatefulWidget {
  final String username;

  const FeedPage({super.key, required this.username});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  Uint8List? videoFile;
  bool paiementValide = false;
  String searchCity = "";
  String userRole = "user";
  @override
void initState() {
  super.initState();

  print("USERNAME CONNECTÉ: ${widget.username}");
}

  List videos = [];
  final PageController pageController = PageController();

  final titleController = TextEditingController();
  final cityController = TextEditingController();
  final priceController = TextEditingController();
  final descriptionController = TextEditingController();


  Future loadFeed() async {
    var response =
        await http.get(Uri.parse("http://127.0.0.1:8000/feed"));

    var data = json.decode(response.body);

    setState(() {
      videos = data;
      videos.sort((a, b) => (b["is_premium"] ? 1 : 0).compareTo(a["is_premium"] ? 1 : 0));
    });
  }

  Future uploadVideo() async {

    if (userRole != "owner") {
  print("❌ Seuls les propriétaires peuvent publier");
  return;
}

    if (!paiementValide) {
      print("❌ Paiement requis");
      return;
    }

  print("UPLOAD LANCÉ");

  if (videoFile == null) {
    print("❌ Aucune vidéo sélectionnée");
    return;
  }

  if (titleController.text.isEmpty ||
      cityController.text.isEmpty ||
      priceController.text.isEmpty ||
      descriptionController.text.isEmpty) {
    print("❌ Champs manquants");
    return;
  }

  var request = http.MultipartRequest(
    "POST",
    Uri.parse("http://127.0.0.1:8000/upload_video"),
  );

  // 🔥 FICHIER (TRÈS IMPORTANT)
  request.files.add(
    http.MultipartFile.fromBytes(
      "file",
      videoFile!,
      filename: "video.mp4",
    ),
  );

  // 🔥 TOUS LES CHAMPS
  request.fields["title"] = titleController.text;
  request.fields["city"] = cityController.text;
  request.fields["price"] = priceController.text;
  request.fields["description"] = descriptionController.text;
  request.fields["username"] = widget.username;

  try {
    var response = await request.send();

    if (response.statusCode == 200) {
      print("✅ Upload réussi");
    } else {
      print("❌ Erreur upload: ${response.statusCode}");
    }
  } catch (e) {
    print("❌ Exception: $e");
  }
}

  @override
  Widget build(BuildContext context) {

    videos.where((video) =>
        video["city"].toLowerCase().contains(searchCity.toLowerCase())
    ).toList();

    return Scaffold(

      appBar: AppBar(title: const Text("ImmoTok")),

      body: Column(
        children: [

          TextField(
            controller: titleController,
            decoration: const InputDecoration(labelText: "Titre"),
          ),

          TextField(
            controller: cityController,
            decoration: const InputDecoration(labelText: "Ville"),
          ),

          TextField(
            controller: priceController,
            decoration: const InputDecoration(labelText: "Prix"),
          ),

          TextField(
            controller: descriptionController,
            decoration: const InputDecoration(labelText: "Description"),
          ),

          TextField(
            decoration: InputDecoration(
              hintText: "Rechercher par ville",
            ),
            onChanged: (value) {
              setState(() {
                searchCity = value;
              });
            },
          ),

          ElevatedButton(
            onPressed: () async {
              final result = await FilePicker.platform.pickFiles(
                type: FileType.video,
              );

              if (result != null) {
                videoFile = result.files.first.bytes;
                print("Vidéo chargée");
              }
            },
            child: Text("Choisir une vidéo"),
          ),

          IconButton(
            icon: Icon(Icons.phone),
            onPressed: () async {
              final url = Uri.parse("https://wa.me/243839697695");

              if (await canLaunchUrl(url)) {
                await launchUrl(url);
              }
            },
          ),

          ElevatedButton(
            onPressed: uploadVideo,
            child: Text("Upload"),
          ),

          const SizedBox(height: 10),

          ElevatedButton(
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text("Paiement Mobile Money"),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [

                      Text("💰 Montant : 5\$"),

                      SizedBox(height: 10),

                      Text(
                        "Envoyez l'argent via :\n"
                        "📱 Airtel Money / M-Pesa / Orange Money\n\n"
                        "Numéro : +243839697695",
                        textAlign: TextAlign.center,
                      ),

                      SizedBox(height: 15),

                      ElevatedButton(
                        onPressed: () {
                          paiementValide = true;
                          Navigator.pop(context);
                          print("✅ Paiement validé");
                        },
                        child: Text("J'ai payé"),
                      )

                    ],
                  ),
                ),
              );
            },
            child: Text("Payer pour publier"),
          ),

          ElevatedButton(
            onPressed: () async {
              await http.post(
                Uri.parse("http://127.0.0.1:8000/make_premium/1"),
              );
              print("🔥 Vidéo mise en premium");
            },
            child: Text("Passer en Premium"),
          ),

          Expanded(
            child: PageView.builder(
              controller: pageController,
              scrollDirection: Axis.vertical,
              itemCount: videos.length,
              itemBuilder: (context, index) {

                var video = videos[index];

                return WebVideoPlayer(
                  controller: pageController,
                  videoId: video["id"], // 👈 AJOUT ICI
                  url: video["video_url"]?.toString() ?? "",
                  title: video["title"]?.toString() ?? "",
                  city: video["city"]?.toString() ?? "",
                  price: video["price"]?.toString() ?? "",
                  description: video["description"]?.toString() ?? "",
                  username: video["username"],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class WebVideoPlayer extends StatefulWidget {

  final PageController controller;
  final String url;
  final String title;
  final String city;
  final String price;
  final String description;
  final String username;
  final int videoId;

  const WebVideoPlayer({
    super.key,
    required this.videoId,
    required this.controller,
    required this.url,
    required this.title,
    required this.city,
    required this.price,
    required this.description,
    required this.username,
  });

  @override
  State<WebVideoPlayer> createState() => _WebVideoPlayerState();
}

class _WebVideoPlayerState extends State<WebVideoPlayer> {

  late String viewId;

  @override
  void initState() {
    super.initState();

    viewId = widget.url;

    final video = html.VideoElement()
      ..src = widget.url
      ..controls = true
      ..autoplay = true
      ..loop = true
      ..style.width = "100%"
      ..style.height = "100%";

    ui.platformViewRegistry.registerViewFactory(
      viewId,
      (int viewId) => video,
    );
  }

  @override
  Widget build(BuildContext context) {

    return GestureDetector(
      onTapDown: (details) {

        final screenWidth = MediaQuery.of(context).size.width;

        if (details.globalPosition.dx > screenWidth / 2) {
          widget.controller.nextPage(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeIn,
          );
        } else {
          widget.controller.previousPage(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeIn,
          );
        }
      },

      child: Container(
        height: MediaQuery.of(context).size.height,
        child: Stack(
          children: [

            // 🎬 Vidéo
            HtmlElementView(viewType: viewId),

            // 📍 Infos vidéo
            Positioned(
              bottom: 20,
              left: 20,
              child: Container(
                color: Colors.black54,
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    // 🏠 TITRE
                    Text(
                      widget.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),

                    // 📍 VILLE
                    Text(
                      "📍 ${widget.city}",
                      style: const TextStyle(color: Colors.white),
                    ),

                    // 💰 PRIX
                    Text(
                      "💰 ${widget.price}",
                      style: const TextStyle(color: Colors.greenAccent),
                    ),

                    // 👤 UTILISATEUR (👉 ICI)
                    Text(
                      "👤 ${widget.username}",
                      style: const TextStyle(color: Colors.white70),
                    ),

                    // 📝 DESCRIPTION LIMITÉE (👉 ICI)
                    Text(
                      widget.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white),
                    ),

                  ],
                ),
              ),
            ),

            // 👉 Boutons à droite
            Positioned(
              right: 10,
              bottom: 80,
              child: Column(
                children: [

                  IconButton(
                    icon: const Icon(Icons.favorite, color: Colors.red),
                    onPressed: () {},
                  ),

                  IconButton(
                    icon: const Icon(Icons.comment, color: Colors.white),
                    onPressed: () {},
                  ),

                  IconButton(
                    icon: const Icon(Icons.share, color: Colors.white),
                    onPressed: () {},
                  ),

                  IconButton(
                    icon: const Icon(Icons.phone, color: Colors.green),
                    onPressed: () {
                      html.window.open(
                        "https://wa.me/243839697695",
                        "_blank",
                      );
                    },
                  ),

                ],
              ),
            ),

          ],
        ),
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {

  final usernameController = TextEditingController();
  final passwordController = TextEditingController();

  Future login() async {

    var response = await http.post(
      Uri.parse("http://127.0.0.1:8000/login"),
      headers: {"Content-Type": "application/json"},
      body: json.encode({
        "username": usernameController.text,
        "password": passwordController.text,
      }),
    );

    var data = json.decode(response.body);

    if (data["message"] == "Connexion réussie") {
      Navigator.push(
  context,
  MaterialPageRoute(
    builder: (_) => FeedPage(username: usernameController.text),
  ),
);
    } else {
      print("Erreur login");
    }
  }

  Future register() async {

  var response = await http.post(
    Uri.parse("http://127.0.0.1:8000/register"),
    headers: {"Content-Type": "application/json"},
    body: json.encode({
      "username": usernameController.text,
      "password": passwordController.text,
      "role": "owner",
    }),
  );

  var data = json.decode(response.body);

  String message = data["message"] ?? data["error"];

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );
}

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [

            TextField(
              controller: usernameController,
              decoration: const InputDecoration(labelText: "Username"),
            ),

            TextField(
              controller: passwordController,
              decoration: const InputDecoration(labelText: "Password"),
              obscureText: true,
            ),

            ElevatedButton(
              onPressed: login,
              child: const Text("Se connecter"),
            ),

            ElevatedButton(
              onPressed: register,
              child: const Text("Créer un compte"),
            ),

          ],
        ),
      ),
    );
  }
}