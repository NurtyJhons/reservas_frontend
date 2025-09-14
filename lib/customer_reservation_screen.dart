import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'customer_reservations_list_screen.dart';
import 'login_screen.dart';
import 'config.dart';

class CustomerReservationScreen extends StatefulWidget {
  const CustomerReservationScreen({super.key});

  @override
  State<CustomerReservationScreen> createState() => _CustomerReservationScreenState();
}

class _CustomerReservationScreenState extends State<CustomerReservationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _dateController = TextEditingController();
  final _startTimeController = TextEditingController();
  final _endTimeController = TextEditingController();
  
  List<dynamic> _locations = [];
  int? _selectedLocationId;
  String _paymentMethod = 'pix';
  List<String> _availableSlots = [];
  bool _isLoadingSlots = false;
  
  String _message = '';
  Color _messageColor = Colors.black;
  bool _isLoading = false;
  bool _isLoadingLocations = true;

  final String baseUrl = Config.baseUrl;

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  Future<void> _loadLocations() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');

    if (token == null) {
      _redirectToLogin();
      return;
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/locations/'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final locations = json.decode(response.body) as List;
        setState(() {
          _locations = locations;
          _isLoadingLocations = false;
        });
      } else if (response.statusCode == 401) {
        _redirectToLogin();
      } else {
        setState(() {
          _message = 'Erro ao carregar locais';
          _messageColor = Colors.red;
          _isLoadingLocations = false;
        });
      }
    } catch (error) {
      setState(() {
        _message = 'Erro de conexão';
        _messageColor = Colors.red;
        _isLoadingLocations = false;
      });
    }
  }

  Future<void> _loadAvailableSlots(int locationId, String date) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');

    if (token == null) {
      _redirectToLogin();
      return;
    }

    setState(() {
      _isLoadingSlots = true;
      _availableSlots = [];
    });

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/locations/$locationId/available-slots/?date=$date'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _availableSlots = List<String>.from(data['available_slots'] ?? []);
          _isLoadingSlots = false;
        });
      } else {
        setState(() {
          _availableSlots = [];
          _isLoadingSlots = false;
        });
      }
    } catch (error) {
      setState(() {
        _availableSlots = [];
        _isLoadingSlots = false;
      });
    }
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    
    if (picked != null) {
      final formattedDate = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      setState(() {
        _dateController.text = formattedDate;
      });
      
      if (_selectedLocationId != null) {
        _loadAvailableSlots(_selectedLocationId!, formattedDate);
      }
    }
  }

  Future<void> _selectTime(bool isStartTime) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    
    if (picked != null) {
      final formattedTime = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      setState(() {
        if (isStartTime) {
          _startTimeController.text = formattedTime;
        } else {
          _endTimeController.text = formattedTime;
        }
      });
    }
  }

  Future<void> _createReservation() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedLocationId == null) {
      setState(() {
        _messageColor = Colors.red;
        _message = 'Selecione um local antes de continuar.';
      });
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');

    if (token == null) {
      _redirectToLogin();
      return;
    }

    setState(() {
      _isLoading = true;
      _message = '';
    });

    final data = {
      'location': _selectedLocationId,
      'date': _dateController.text,
      'start_time': _startTimeController.text,
      'end_time': _endTimeController.text,
      'payment_method': _paymentMethod,
    };

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/reservations/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode(data),
      );

      if (response.statusCode == 201) {
        setState(() {
          _messageColor = Colors.green;
          _message = 'Reserva realizada com sucesso!';
        });
        _clearForm();
      } else if (response.statusCode == 401) {
        _redirectToLogin();
      } else {
        final errorData = json.decode(response.body);
        setState(() {
          _messageColor = Colors.red;
          _message = 'Erro: ${errorData['detail'] ?? errorData.toString()}';
        });
      }
    } catch (error) {
      setState(() {
        _messageColor = Colors.red;
        _message = 'Erro ao enviar reserva.';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _clearForm() {
    _dateController.clear();
    _startTimeController.clear();
    _endTimeController.clear();
    setState(() {
      _selectedLocationId = null;
      _paymentMethod = 'pix';
      _availableSlots = [];
    });
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
    _redirectToLogin();
  }

  void _redirectToLogin() {
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  void _showLocationDetails(Map<String, dynamic> location) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => LocationDetailsModal(
        location: location,
        availableSlots: _availableSlots,
        isLoadingSlots: _isLoadingSlots,
        onSelect: () {
          setState(() {
            _selectedLocationId = location['id'];
          });
          Navigator.pop(context);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fazer Reserva'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.list),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CustomerReservationsListScreen(),
                ),
              );
            },
            tooltip: 'Minhas Reservas',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: _isLoadingLocations
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Escolha um Local',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  
                  // Lista de locais
                  Expanded(
                    flex: 2,
                    child: _locations.isEmpty
                        ? const Center(child: Text('Nenhum local disponível'))
                        : GridView.builder(
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                              childAspectRatio: 0.8,
                            ),
                            itemCount: _locations.length,
                            itemBuilder: (context, index) {
                              final location = _locations[index];
                              final isSelected = _selectedLocationId == location['id'];
                              
                              return Card(
                                elevation: isSelected ? 8 : 2,
                                color: isSelected ? Colors.blue.shade50 : null,
                                child: InkWell(
                                  onTap: () => _showLocationDetails(location),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Container(
                                          width: double.infinity,
                                          decoration: BoxDecoration(
                                            borderRadius: const BorderRadius.vertical(
                                              top: Radius.circular(12),
                                            ),
                                            image: DecorationImage(
                                              image: NetworkImage(
                                                (location['images'] != null && 
                                                 location['images'].isNotEmpty)
                                                    ? location['images'][0]
                                                    : 'https://via.placeholder.com/250x150?text=Sem+Imagem',
                                              ),
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                          child: isSelected
                                              ? Container(
                                                  decoration: BoxDecoration(
                                                    color: Colors.blue.withOpacity(0.3),
                                                    borderRadius: const BorderRadius.vertical(
                                                      top: Radius.circular(12),
                                                    ),
                                                  ),
                                                  child: const Center(
                                                    child: Icon(
                                                      Icons.check_circle,
                                                      color: Colors.white,
                                                      size: 32,
                                                    ),
                                                  ),
                                                )
                                              : null,
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              location['name'] ?? 'Nome não disponível',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'R\$ ${double.tryParse(location['price_per_hour'].toString())?.toStringAsFixed(2) ?? '0.00'}/h',
                                              style: TextStyle(
                                                color: Colors.green.shade700,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  
                  const Divider(),
                  
                  // Formulário de reserva
                  const Text(
                    'Dados da Reserva',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  
                  Expanded(
                    flex: 1,
                    child: SingleChildScrollView(
                      child: Form(
                        key: _formKey,
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _dateController,
                                    decoration: const InputDecoration(
                                      labelText: 'Data',
                                      border: OutlineInputBorder(),
                                      suffixIcon: Icon(Icons.calendar_today),
                                    ),
                                    readOnly: true,
                                    onTap: _selectDate,
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Campo obrigatório';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: _paymentMethod,
                                    decoration: const InputDecoration(
                                      labelText: 'Pagamento',
                                      border: OutlineInputBorder(),
                                    ),
                                    items: const [
                                      DropdownMenuItem(value: 'pix', child: Text('PIX')),
                                      DropdownMenuItem(value: 'boleto', child: Text('Boleto')),
                                      DropdownMenuItem(value: 'cartao', child: Text('Cartão')),
                                    ],
                                    onChanged: (value) {
                                      if (value != null) {
                                        setState(() {
                                          _paymentMethod = value;
                                        });
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _startTimeController,
                                    decoration: const InputDecoration(
                                      labelText: 'Início',
                                      border: OutlineInputBorder(),
                                      suffixIcon: Icon(Icons.access_time),
                                    ),
                                    readOnly: true,
                                    onTap: () => _selectTime(true),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Campo obrigatório';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: TextFormField(
                                    controller: _endTimeController,
                                    decoration: const InputDecoration(
                                      labelText: 'Fim',
                                      border: OutlineInputBorder(),
                                      suffixIcon: Icon(Icons.access_time),
                                    ),
                                    readOnly: true,
                                    onTap: () => _selectTime(false),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Campo obrigatório';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                            
                            const SizedBox(height: 24),
                            
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _createReservation,
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white,
                                ),
                                child: _isLoading
                                    ? const CircularProgressIndicator(color: Colors.white)
                                    : const Text('Fazer Reserva', style: TextStyle(fontSize: 16)),
                              ),
                            ),
                            
                            if (_message.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: _messageColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: _messageColor.withOpacity(0.3)),
                                ),
                                child: Text(
                                  _message,
                                  style: TextStyle(color: _messageColor),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  @override
  void dispose() {
    _dateController.dispose();
    _startTimeController.dispose();
    _endTimeController.dispose();
    super.dispose();
  }
}

class LocationDetailsModal extends StatefulWidget {
  final Map<String, dynamic> location;
  final List<String> availableSlots;
  final bool isLoadingSlots;
  final VoidCallback onSelect;

  const LocationDetailsModal({
    super.key,
    required this.location,
    required this.availableSlots,
    required this.isLoadingSlots,
    required this.onSelect,
  });

  @override
  State<LocationDetailsModal> createState() => _LocationDetailsModalState();
}

class _LocationDetailsModalState extends State<LocationDetailsModal> {
  int _currentImageIndex = 0;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.location['images'] as List? ?? [];
    final displayImages = images.isNotEmpty 
        ? images 
        : ['https://via.placeholder.com/400x200?text=Sem+Imagem'];

    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  widget.location['name'] ?? 'Nome não disponível',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          
          const SizedBox(height: 16),
          
          // Imagens
          SizedBox(
            height: 200,
            child: Stack(
              children: [
                PageView.builder(
                  controller: _pageController,
                  onPageChanged: (index) {
                    setState(() {
                      _currentImageIndex = index;
                    });
                  },
                  itemCount: displayImages.length,
                  itemBuilder: (context, index) {
                    return Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        image: DecorationImage(
                          image: NetworkImage(displayImages[index]),
                          fit: BoxFit.cover,
                        ),
                      ),
                    );
                  },
                ),
                if (displayImages.length > 1) ...[
                  Positioned(
                    left: 8,
                    top: 0,
                    bottom: 0,
                    child: IconButton(
                      onPressed: () {
                        if (_currentImageIndex > 0) {
                          _pageController.previousPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        }
                      },
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.arrow_back_ios, color: Colors.white),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 8,
                    top: 0,
                    bottom: 0,
                    child: IconButton(
                      onPressed: () {
                        if (_currentImageIndex < displayImages.length - 1) {
                          _pageController.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        }
                      },
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.arrow_forward_ios, color: Colors.white),
                      ),
                    ),
                  ),
                ],
                if (displayImages.length > 1)
                  Positioned(
                    bottom: 8,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: displayImages.asMap().entries.map((entry) {
                        return Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _currentImageIndex == entry.key
                                ? Colors.white
                                : Colors.white.withOpacity(0.5),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Informações do local
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.attach_money, color: Colors.green.shade700),
                      const SizedBox(width: 8),
                      Text(
                        'R\$ ${double.tryParse(widget.location['price_per_hour'].toString())?.toStringAsFixed(2) ?? '0.00'} por hora',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.green.shade700,
                        ),
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 12),
                  
                  Row(
                    children: [
                      const Icon(Icons.location_on, color: Colors.grey),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.location['address'] ?? 'Endereço não informado',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 16),
                  
                  const Text(
                    'Descrição:',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.location['description'] ?? 'Sem descrição disponível',
                    style: const TextStyle(fontSize: 14),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  const Text(
                    'Horários Disponíveis Hoje:',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  
                  if (widget.isLoadingSlots)
                    const Center(child: CircularProgressIndicator())
                  else if (widget.availableSlots.isEmpty)
                    const Text(
                      'Nenhum horário disponível hoje.',
                      style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: widget.availableSlots.map((slot) {
                        return Chip(
                          label: Text(slot),
                          backgroundColor: Colors.green.shade50,
                          labelStyle: TextStyle(color: Colors.green.shade700),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Botão de seleção
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: widget.onSelect,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
              ),
              child: const Text('Selecionar este Local', style: TextStyle(fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }
}