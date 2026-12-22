import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/models/seller_models.dart';
import '../../data/seller_repository.dart';

class AddEditProductScreen extends StatefulWidget {
  const AddEditProductScreen({super.key, this.product});

  final SellerProduct? product;

  @override
  State<AddEditProductScreen> createState() => _AddEditProductScreenState();
}

class _AddEditProductScreenState extends State<AddEditProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _category = TextEditingController();
  final _price = TextEditingController();
  final _comparePrice = TextEditingController();
  final _stock = TextEditingController();
  final _description = TextEditingController();
  final _imageUrl = TextEditingController();
  final _brand = TextEditingController();
  final _picker = ImagePicker();
  final _repository = SellerRepository();
  final List<String> _images = [];
  final List<_VariantDraft> _variants = [];
  bool _isSaving = false;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    if (product != null) {
      _name.text = product.name;
      _category.text = product.category;
      _price.text = product.price.toString();
      _comparePrice.text = product.compareAtPrice.toString();
      _stock.text = product.stock.toString();
      _description.text = product.description;
      _imageUrl.text = product.imageUrl;
      _brand.text = product.brand;
      _images.addAll(product.images);
      for (final variant in product.variants) {
        _variants.add(_VariantDraft.fromJson(variant));
      }
      if (_images.isEmpty && product.imageUrl.isNotEmpty) {
        _images.add(product.imageUrl);
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _price.dispose();
    _comparePrice.dispose();
    _stock.dispose();
    _description.dispose();
    _imageUrl.dispose();
    _brand.dispose();
    for (final variant in _variants) {
      variant.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImages() async {
    final picked = await _picker.pickMultiImage(
      maxWidth: 1800,
      imageQuality: 85,
    );
    if (picked.isEmpty || !mounted) return;
    if (_images.length + picked.length > 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A product can have up to 10 images.')),
      );
      return;
    }
    setState(() => _isUploading = true);
    try {
      for (final image in picked) {
        final url = await _repository.uploadProductImage(image);
        if (!mounted) return;
        setState(() {
          _images.add(url);
          if (_imageUrl.text.trim().isEmpty) _imageUrl.text = url;
        });
      }
    } catch (error) {
      if (mounted) {
        final message =
            error.toString().toLowerCase().contains('bucket not found')
            ? "Image storage isn't set up. Run "
                  "supabase/migrations/202612180001_seller_product_images.sql "
                  'in the Supabase SQL Editor, then try again. You can also '
                  'paste an HTTPS image URL below.'
            : 'Image upload failed: $error';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _isSaving || _isUploading) return;
    final imageUrls = {
      ..._images,
      if (_imageUrl.text.trim().isNotEmpty) _imageUrl.text.trim(),
    }.toList();
    final hasInvalidVariant = _variants.any((variant) {
      final price = double.tryParse(variant.price.text.trim());
      return (variant.size.text.trim().isEmpty &&
              variant.color.text.trim().isEmpty) ||
          int.tryParse(variant.stock.text.trim()) == null ||
          (variant.price.text.trim().isNotEmpty &&
              (price == null || !price.isFinite || price <= 0));
    });
    if (imageUrls.length > 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A product can have up to 10 images.')),
      );
      return;
    }
    if (hasInvalidVariant) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Each variant needs a size or color and valid stock.'),
        ),
      );
      return;
    }
    setState(() => _isSaving = true);
    try {
      final product = SellerProduct(
        id: widget.product?.id ?? '',
        name: _name.text.trim(),
        description: _description.text.trim(),
        category: _category.text.trim(),
        imageUrl: _imageUrl.text.trim().isNotEmpty
            ? _imageUrl.text.trim()
            : _images.isEmpty
            ? ''
            : _images.first,
        price: double.parse(_price.text.trim()),
        compareAtPrice: _comparePrice.text.trim().isEmpty
            ? double.parse(_price.text.trim())
            : double.parse(_comparePrice.text.trim()),
        stock: int.parse(_stock.text.trim()),
        isActive: true,
        brand: _brand.text.trim(),
        images: imageUrls,
        variants: _variants.map((variant) => variant.toJson()).toList(),
      );
      if (widget.product == null) {
        await _repository.createProduct(product.toJson());
      } else {
        await _repository.updateProduct(widget.product!.id, product.toJson());
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Product could not be saved: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.product == null ? 'Add product' : 'Edit product'),
    ),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          OutlinedButton.icon(
            onPressed: _isUploading ? null : _pickImages,
            icon: _isUploading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add_photo_alternate_outlined),
            label: Text(
              _isUploading ? 'Uploading images...' : 'Choose product images',
            ),
          ),
          if (_images.isNotEmpty)
            SizedBox(
              height: 120,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _images.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) => Stack(
                  children: [
                    Image.network(
                      _images[index],
                      width: 120,
                      height: 120,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox(
                        width: 120,
                        child: Icon(Icons.image_not_supported),
                      ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: IconButton.filledTonal(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() {
                          final removed = _images.removeAt(index);
                          if (_imageUrl.text.trim() == removed) {
                            _imageUrl.text = _images.isEmpty
                                ? ''
                                : _images.first;
                          }
                        }),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          _field(_imageUrl, 'Image URL (optional)', required: false),
          _field(_name, 'Product name'),
          _field(_brand, 'Brand (optional)', required: false),
          _field(_category, 'Category'),
          _field(
            _price,
            'Price',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            numeric: true,
          ),
          _field(
            _comparePrice,
            'Compare-at price (optional)',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            required: false,
            numeric: true,
          ),
          _field(
            _stock,
            'Stock quantity',
            keyboardType: TextInputType.number,
            integer: true,
          ),
          _field(_description, 'Description', maxLines: 4, required: false),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Variants',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _variants.add(_VariantDraft())),
                icon: const Icon(Icons.add),
                label: const Text('Add variant'),
              ),
            ],
          ),
          for (var index = 0; index < _variants.length; index++)
            _variantFields(index),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _isSaving || _isUploading ? null : _save,
            child: Text(_isSaving ? 'Saving...' : 'Save product'),
          ),
        ],
      ),
    ),
  );

  Widget _variantFields(int index) {
    final variant = _variants[index];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text('Variant ${index + 1}')),
                IconButton(
                  tooltip: 'Remove variant',
                  onPressed: () => setState(() {
                    _variants.removeAt(index).dispose();
                  }),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(child: _field(variant.size, 'Size', required: false)),
                const SizedBox(width: 8),
                Expanded(
                  child: _field(variant.color, 'Color', required: false),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: _field(
                    variant.price,
                    'Price (optional)',
                    required: false,
                    numeric: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _field(
                    variant.stock,
                    'Stock',
                    required: true,
                    integer: true,
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    int maxLines = 1,
    bool required = true,
    bool numeric = false,
    bool integer = false,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: (value) {
        final text = value?.trim() ?? '';
        if (required && text.isEmpty) return 'Required';
        if (numeric && text.isNotEmpty && double.tryParse(text) == null) {
          return 'Enter a valid amount';
        }
        if (integer && (int.tryParse(text) == null || int.parse(text) < 0)) {
          return 'Enter a non-negative whole number';
        }
        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}

class _VariantDraft {
  _VariantDraft({
    String size = '',
    String color = '',
    String price = '',
    String stock = '0',
  }) : size = TextEditingController(text: size),
       color = TextEditingController(text: color),
       price = TextEditingController(text: price),
       stock = TextEditingController(text: stock);

  factory _VariantDraft.fromJson(Map<String, dynamic> json) => _VariantDraft(
    size: json['size']?.toString() ?? '',
    color: json['color']?.toString() ?? '',
    price: json['price']?.toString() ?? '',
    stock: json['stock']?.toString() ?? '0',
  );

  final TextEditingController size;
  final TextEditingController color;
  final TextEditingController price;
  final TextEditingController stock;

  Map<String, dynamic> toJson() => {
    'size': size.text.trim(),
    'color': color.text.trim(),
    'price': price.text.trim().isEmpty
        ? null
        : double.tryParse(price.text.trim()),
    'stock': int.tryParse(stock.text.trim()) ?? 0,
  };

  void dispose() {
    size.dispose();
    color.dispose();
    price.dispose();
    stock.dispose();
  }
}
