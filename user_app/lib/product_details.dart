import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:user_app/chat_page.dart';
import 'package:user_app/theme.dart';
import 'package:user_app/widgets/custom_button.dart';
import 'package:user_app/widgets/custom_card.dart';
import 'package:user_app/widgets/custom_app_bar.dart';
import 'package:user_app/widgets/custom_text_field.dart';
import 'package:url_launcher/url_launcher.dart';

class ProductDetailsPage extends StatefulWidget {
  final Map<String, dynamic> product;

  const ProductDetailsPage({super.key, required this.product});

  @override
  State<ProductDetailsPage> createState() => _ProductDetailsPageState();
}

class _ProductDetailsPageState extends State<ProductDetailsPage> {
  final supabase = Supabase.instance.client;
  late Map<String, dynamic> sellerData;
  bool isLoadingSeller = true;
  bool isFavorite = false;

  void _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(
      scheme: 'tel',
      path: phoneNumber,
    );
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not launch phone call')),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    fetchSellerDetails();
    checkIfFavorite();
  }

  Future<void> checkIfFavorite() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    try {
      final response = await supabase
          .from('tbl_favourite')
          .select()
          .match({
            'user_id': user.id,
            'product_id': widget.product['id'],
          })
          .maybeSingle();

      if (mounted) {
        setState(() {
          isFavorite = response != null;
        });
      }
    } catch (e) {
      debugPrint("Favorite Check Error: $e");
    }
  }

  Future<void> _toggleFavorite() async {
    final user = supabase.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to add to favorites')),
      );
      return;
    }

    setState(() => isFavorite = !isFavorite);

    try {
      if (isFavorite) {
        await supabase.from('tbl_favourite').insert({
          'user_id': user.id,
          'product_id': widget.product['id'],
        });
      } else {
        await supabase.from('tbl_favourite').delete().match({
          'user_id': user.id,
          'product_id': widget.product['id'],
        });
      }
    } catch (e) {
      debugPrint("Toggle Favorite Error: $e");
      // Rollback UI
      setState(() => isFavorite = !isFavorite);
    }
  }

  Future<void> fetchSellerDetails() async {
    try {
      final sellerId = widget.product['user_id'];
      final response = await supabase
          .from('tbl_user')
          .select()
          .eq('id', sellerId)
          .single();

      setState(() {
        sellerData = response;
        isLoadingSeller = false;
      });
    } catch (e) {
      debugPrint("Seller Error: $e");
      setState(() => isLoadingSeller = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sellerId = widget.product['user_id'];

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: CustomAppBar(
        title: "Product Details",
        actions: [
          IconButton(
            icon: Icon(
              isFavorite ? Icons.favorite : Icons.favorite_border,
              color: isFavorite ? Colors.red : null,
            ),
            onPressed: _toggleFavorite,
          ),
          const SizedBox(width: 8),
          const Icon(Icons.share_outlined),
          const SizedBox(width: 16),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// IMAGE SECTION
            Container(
              height: 320,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppTheme.card,
                image: DecorationImage(
                  image: NetworkImage(widget.product['image_url'] ?? ''),
                  fit: BoxFit.cover,
                ),
              ),
            ),
            
            const SizedBox(height: AppTheme.spacing),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTheme.padding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  /// PRICE + TITLE
                  CustomCard(
                    padding: const EdgeInsets.all(AppTheme.padding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "₹ ${widget.product['product_price']}",
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: AppTheme.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.product['product_name'] ?? '',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Icon(Icons.location_on_outlined, size: 18, color: AppTheme.textSecondary),
                            const SizedBox(width: 6),
                            Text(
                              widget.product['tbl_place']?['place_name'] ?? 'Location',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary),
                            ),
                            const Spacer(),
                            Text("Today", style: Theme.of(context).textTheme.bodySmall),
                          ],
                        )
                      ],
                    ),
                  ),

                  const SizedBox(height: AppTheme.padding),

                  /// SELLER CARD
                  isLoadingSeller
                      ? CustomCard(
                          padding: const EdgeInsets.all(AppTheme.padding),
                          child: const Center(
                            child: CircularProgressIndicator(),
                          ),
                        )
                      : CustomCard(
                          padding: const EdgeInsets.all(AppTheme.padding),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundColor: AppTheme.background,
                                    backgroundImage: sellerData['user_photo'] != null
                                        ? NetworkImage(sellerData['user_photo'])
                                        : null,
                                    child: sellerData['user_photo'] == null
                                        ? const Icon(Icons.person, color: AppTheme.primary)
                                        : null,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          sellerData['user_name'] ?? 'Seller',
                                          style: Theme.of(context).textTheme.titleMedium,
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(Icons.star, size: 14, color: Colors.orangeAccent),
                                            const SizedBox(width: 4),
                                            Text(
                                              "${sellerData['rating'] ?? 0.0} • Member since ${sellerData['created_at']?.split('T')[0] ?? '2024'}",
                                              style: Theme.of(context).textTheme.bodySmall,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.arrow_forward_ios, size: 16, color: AppTheme.textSecondary),
                                ],
                              ),
                              const SizedBox(height: 12),
                              if (sellerData['user_contact'] != null && sellerData['user_contact'].toString().isNotEmpty)
                                GestureDetector(
                                  onTap: () => _makePhoneCall(sellerData['user_contact'].toString()),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.phone, size: 16, color: AppTheme.primary),
                                      const SizedBox(width: 8),
                                      Text(
                                        sellerData['user_contact'].toString(),
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          color: AppTheme.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),

                  const SizedBox(height: AppTheme.padding),

                  /// DESCRIPTION
                  CustomCard(
                    padding: const EdgeInsets.all(AppTheme.padding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Description",
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.product['product_description'] ?? 'No description provided.',
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppTheme.padding),

                  /// SAFETY TIPS
                  CustomCard(
                    padding: const EdgeInsets.all(AppTheme.padding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.security, color: AppTheme.success, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              "Safety Tips",
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildSafetyTip("Meet seller in a safe public place"),
                        const SizedBox(height: 8),
                        _buildSafetyTip("Check the item before payment"),
                        const SizedBox(height: 8),
                        _buildSafetyTip("Avoid advance payments"),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
      ),
      
      /// STICKY BOTTOM ACTIONS
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(AppTheme.padding),
        decoration: BoxDecoration(
          color: AppTheme.card,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomButton(
                text: "Chat with seller",
                icon: const Icon(Icons.chat_bubble_outline, size: 20),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatPage(
                        peerId: sellerId,
                        productId: widget.product['id']?.toString(),
                        productName: widget.product['product_name'],
                        productImage: widget.product['image_url'],
                        price: widget.product['product_price'].toString(),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: CustomButton(
                      text: "Call",
                      isSecondary: true,
                      icon: const Icon(Icons.phone_outlined, size: 20),
                      onPressed: () {
                        if (sellerData['user_contact'] != null && sellerData['user_contact'].toString().isNotEmpty) {
                          _makePhoneCall(sellerData['user_contact'].toString());
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Seller phone number not available')),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSafetyTip(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("• ", style: TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 14),
          ),
        ),
      ],
    );
  }
}

