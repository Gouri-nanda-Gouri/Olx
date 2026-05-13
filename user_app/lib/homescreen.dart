import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:user_app/product_details.dart';
import 'package:user_app/subcategory_page.dart';
import 'package:user_app/theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final supabase = Supabase.instance.client;

  List<Map<String, dynamic>> categories = [];
  List<Map<String, dynamic>> allProducts = [];
  List<Map<String, dynamic>> filteredProducts = [];
  Set<int> likedProductIds = {};
  late TextEditingController searchController;
  late TextEditingController locationController;

  bool isLoading = true;
  String selectedLocation = "All Locations";
  List<Map<String, dynamic>> districts = [];
  List<Map<String, dynamic>> places = [];
  int? selectedDistrictId;
  int? selectedPlaceId;

  @override
  void initState() {
    super.initState();
    searchController = TextEditingController();
    locationController = TextEditingController();
    searchController.addListener(_filterProducts);
    loadData();
  }

  @override
  void dispose() {
    searchController.dispose();
    locationController.dispose();
    super.dispose();
  }

  void _filterProducts() {
    setState(() {
      filteredProducts = allProducts.where((product) {
        final name = product['product_name']?.toString().toLowerCase() ?? '';
        final query = searchController.text.toLowerCase();
        
        final matchesSearch = name.contains(query);
        
        bool matchesLocation = true;
        if (selectedPlaceId != null) {
          matchesLocation = product['place_id'] == selectedPlaceId;
        } else if (selectedDistrictId != null) {
          matchesLocation = product['district_id'] == selectedDistrictId;
        }
        
        return matchesSearch && matchesLocation;
      }).toList();
    });
  }

  Future<void> loadData() async {
    try {
      await Future.wait([
        fetchCategories(),
        fetchProducts(),
        fetchLikedProducts(),
        fetchDistrictsAndPlaces(),
      ]);
    } catch (e) {
      debugPrint("Load Error: $e");
    } finally {
      setState(() => isLoading = false);
    }
  }

  /// 🔥 FETCH ALL PRODUCTS (NO FILTER ISSUE)
  Future<void> fetchProducts() async {
    try {
      final response = await supabase
          .from('tbl_product')
          .select('*, tbl_place(place_name)')
          .order('created_at', ascending: false);

      print("🔥 PRODUCTS: $response");

      allProducts = List<Map<String, dynamic>>.from(response);
      filteredProducts = List.from(allProducts);
    } catch (e) {
      debugPrint("Product Error: $e");
    }
  }

  /// 🔥 FETCH CATEGORIES
  Future<void> fetchCategories() async {
    final response = await supabase.from('tbl_category').select();
    categories = List<Map<String, dynamic>>.from(response);
  }

  /// 🔥 FETCH LIKED
  Future<void> fetchLikedProducts() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    try {
      final response = await supabase
          .from('tbl_favourite')
          .select('product_id')
          .eq('user_id', user.id);

      likedProductIds = (response as List)
          .map<int>((e) =>
              int.tryParse(e['product_id'].toString()) ?? 0)
          .where((id) => id != 0)
          .toSet();
    } catch (e) {
      debugPrint("Like Error: $e");
    }
  }

  Future<void> fetchDistrictsAndPlaces() async {
    try {
      final districtRes = await supabase.from('tbl_district').select();
      final placeRes = await supabase.from('tbl_place').select();
      districts = List<Map<String, dynamic>>.from(districtRes);
      places = List<Map<String, dynamic>>.from(placeRes);
    } catch (e) {
      debugPrint("Location Data Error: $e");
    }
  }

  /// 🔥 TOGGLE LIKE
  Future<void> toggleLike(int productId) async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    final isLiked = likedProductIds.contains(productId);

    setState(() {
      if (isLiked) {
        likedProductIds.remove(productId);
      } else {
        likedProductIds.add(productId);
      }
    });

    try {
      if (isLiked) {
        await supabase.from('tbl_favourite').delete().match({
          'user_id': user.id,
          'product_id': productId,
        });
      } else {
        await supabase.from('tbl_favourite').insert({
          'user_id': user.id,
          'product_id': productId,
        });
      }
    } catch (e) {
      debugPrint("Toggle Error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [

            /// 🔥 HEADER
            SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.all(AppTheme.padding),
                decoration: const BoxDecoration(
                  color: AppTheme.primary,
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(30),
                    bottomRight: Radius.circular(30),
                  ),
                ),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _showLocationPicker,
                      child: Row(
                        children: [
                          const Icon(Icons.location_on, color: Colors.white),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              selectedLocation,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down, color: Colors.white),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: searchController,
                      decoration: InputDecoration(
                        hintText: "Search products...",
                        filled: true,
                        fillColor: Colors.white,
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            /// 🔥 CATEGORY GRID
            if (searchController.text.isEmpty)
              SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: categories.length,
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.8,
                  ),
                  itemBuilder: (context, index) {
                    final c = categories[index];

                    return GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SubCategoryPage(
                              categoryId: c['id'],
                              categoryName: c['category_name'],
                            ),
                          ),
                        );
                      },
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundImage: c['category_image'] != null
                                ? NetworkImage(c['category_image'])
                                : null,
                            child: c['category_image'] == null
                                ? const Icon(Icons.category)
                                : null,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            c['category_name'] ?? '',
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),

            /// 🔥 TITLE
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  searchController.text.isNotEmpty ? "Search Results" : "All Products",
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ),

            /// 🔥 PRODUCTS GRID
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
              sliver: filteredProducts.isEmpty
                  ? const SliverToBoxAdapter(
                      child: Center(child: Text("No products available")),
                    )
                  : SliverGrid(
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final p = filteredProducts[i];
                          final int productId =
                              int.tryParse(p['id'].toString()) ?? 0;

                          return ProductCard(
                            title: p['product_name'] ?? '',
                            price: "₹${p['product_price'] ?? 0}",
                            location:
                                p['tbl_place']?['place_name'] ?? '',
                            imageUrl: p['image_url'] ?? '',
                            isLiked:
                                likedProductIds.contains(productId),
                            onLikeTap: () => toggleLike(productId),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ProductDetailsPage(product: p),
                                ),
                              );
                            },
                          );
                        },
                        childCount: filteredProducts.length,
                      ),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 16,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.72,
                      ),
                    ),
            ),
            
            /// 🔥 BOTTOM PADDING TO PREVENT CONTENT HIDING BEHIND NAV BAR
            const SliverToBoxAdapter(
              child: SizedBox(height: 80),
            ),
          ],
        ),
      ),
    );
  }

  void _showLocationPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _LocationBottomSheet(
        districts: districts,
        places: places,
        onLocationSelected: (districtId, placeId, locationName) {
          setState(() {
            selectedDistrictId = districtId;
            selectedPlaceId = placeId;
            selectedLocation = locationName;
          });
          _filterProducts();
        },
      ),
    );
  }
}

class _LocationBottomSheet extends StatefulWidget {
  final List<Map<String, dynamic>> districts;
  final List<Map<String, dynamic>> places;
  final Function(int?, int?, String) onLocationSelected;

  const _LocationBottomSheet({
    required this.districts,
    required this.places,
    required this.onLocationSelected,
  });

  @override
  State<_LocationBottomSheet> createState() => _LocationBottomSheetState();
}

class _LocationBottomSheetState extends State<_LocationBottomSheet> {
  int? currentDistrictId;
  bool showingPlaces = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppTheme.divider)),
            ),
            child: Row(
              children: [
                if (showingPlaces)
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => setState(() => showingPlaces = false),
                  ),
                Text(
                  showingPlaces ? "Select Place" : "Select District",
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    widget.onLocationSelected(null, null, "All Locations");
                    Navigator.pop(context);
                  },
                  child: const Text("Clear"),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: showingPlaces ? _buildPlacesList() : _buildDistrictsList(),
          ),
        ],
      ),
    );
  }

  Widget _buildDistrictsList() {
    return ListView.builder(
      itemCount: widget.districts.length,
      itemBuilder: (context, index) {
        final district = widget.districts[index];
        return ListTile(
          title: Text(district['district_name']),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            setState(() {
              currentDistrictId = district['id'];
              showingPlaces = true;
            });
          },
        );
      },
    );
  }

  Widget _buildPlacesList() {
    final filteredPlaces = widget.places
        .where((p) => p['district_id'] == currentDistrictId)
        .toList();
    
    final districtName = widget.districts.firstWhere((d) => d['id'] == currentDistrictId)['district_name'];

    return ListView(
      children: [
        ListTile(
          title: Text("All in $districtName"),
          leading: const Icon(Icons.location_on, color: AppTheme.primary),
          onTap: () {
            widget.onLocationSelected(currentDistrictId, null, districtName);
            Navigator.pop(context);
          },
        ),
        const Divider(),
        ...filteredPlaces.map((place) => ListTile(
          title: Text(place['place_name']),
          onTap: () {
            widget.onLocationSelected(currentDistrictId, place['place_id'], "${place['place_name']}, $districtName");
            Navigator.pop(context);
          },
        )),
      ],
    );
  }
}

/// 🔥 PRODUCT CARD
class ProductCard extends StatelessWidget {
  final String title;
  final String price;
  final String location;
  final String imageUrl;
  final bool isLiked;
  final VoidCallback onLikeTap;
  final VoidCallback onTap;

  const ProductCard({
    super.key,
    required this.title,
    required this.price,
    required this.location,
    required this.imageUrl,
    required this.isLiked,
    required this.onLikeTap,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.card,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            /// IMAGE
            Expanded(
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(16)),
                    child: imageUrl.isNotEmpty
                        ? Image.network(
                            imageUrl,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          )
                        : Container(color: Colors.grey.shade300),
                  ),
                  Positioned(
                    right: 5,
                    top: 5,
                    child: IconButton(
                      icon: Icon(
                        isLiked
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color: isLiked ? Colors.red : Colors.grey,
                      ),
                      onPressed: onLikeTap,
                    ),
                  )
                ],
              ),
            ),

            /// DETAILS
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(price,
                      style:
                          const TextStyle(fontWeight: FontWeight.bold)),
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text(location,
                      style: const TextStyle(
                          fontSize: 11, color: Colors.grey)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}