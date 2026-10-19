// Generated from the Kotlin app's VehicleCatalogue.kt and TwoWheelerServiceMaster.kt.
// The bundled masters: used until the operator-published copies arrive from Firestore.
part of 'catalogue.dart';

CatalogueEntry _e(String title, double price) => CatalogueEntry(title, price, VehicleCategory.twoWheeler);

final List<VehicleTypeSpec> _twoWheelerTypes = [
        VehicleTypeSpec(
            'Motorcycle', VehicleCategory.twoWheeler, {
                'Hero': {
                    'Splendor Plus': ['Standard', 'Self Start', 'i3S', 'Black & Accent'],
                    'HF Deluxe': ['Kick Start', 'Self Start', 'i3S'],
                    'Passion Pro': ['Drum', 'Disc'],
                    'Glamour': ['Drum', 'Disc', 'XTEC'],
                    'Xtreme 125R': ['Drum', 'Disc', 'Connected']
                },
                'Honda': {
                    'Shine': ['Drum', 'Disc', 'SP 125'],
                    'SP 125': ['Drum', 'Disc'],
                    'Unicorn': ['Standard'],
                    'Hornet 2.0': ['Standard', 'Repsol Edition']
                },
                'Bajaj': {
                    'Pulsar 125': ['Drum', 'Disc', 'Carbon Fibre'],
                    'Pulsar 150': ['Neon', 'Twin Disc', 'Single Disc'],
                    'Platina 100': ['Drum', 'ES', 'Comfortec'],
                    'Avenger 220': ['Cruise', 'Street']
                },
                'TVS': {
                    'Apache RTR 160': ['Drum', 'Disc', '4V'],
                    'Raider 125': ['Drum', 'Disc', 'SmartXonnect'],
                    'Radeon': ['Drum', 'Disc'],
                    'Sport': ['Kick', 'Electric Start']
                },
                'Yamaha': {
                    'FZ-S': ['FI V3', 'FI V4', 'Deluxe'],
                    'R15': ['V4', 'V4 M', 'S'],
                    'MT-15': ['V2', 'Standard'],
                    'Saluto': ['Drum', 'Disc']
                },
                'Suzuki': {
                    'Gixxer': ['Standard', 'SF', 'SF 250'],
                    'Intruder': ['Standard', 'FI']
                },
                'Royal Enfield': {
                    'Classic 350': ['Redditch', 'Halcyon', 'Signals', 'Chrome', 'Dark'],
                    'Bullet 350': ['Standard', 'Military', 'Black Gold'],
                    'Hunter 350': ['Retro', 'Metro', 'Rebel'],
                    'Himalayan': ['Standard', '450'],
                    'Meteor 350': ['Fireball', 'Stellar', 'Supernova']
                }
            }
        ),
        VehicleTypeSpec(
            'Scooter', VehicleCategory.twoWheeler, {
                'Honda': {
                    'Activa 6G': ['STD', 'DLX', 'H-Smart'],
                    'Activa 125': ['Drum', 'Disc', 'H-Smart'],
                    'Dio': ['STD', 'DLX', 'H-Smart'],
                    'Grazia': ['Drum', 'Disc']
                },
                'TVS': {
                    'Jupiter': ['Drum', 'Disc', 'ZX', 'Classic'],
                    'Jupiter 125': ['Drum', 'Disc', 'SmartXonnect'],
                    'Ntorq 125': ['Drum', 'Disc', 'Race XP', 'Super Squad'],
                    'Zest 110': ['Standard', 'Himalayan Highs']
                },
                'Suzuki': {
                    'Access 125': ['Drum', 'Disc', 'Ride Connect'],
                    'Burgman Street': ['Standard', '125 EX'],
                    'Avenis 125': ['Standard', 'Ride Connect']
                },
                'Hero': {
                    'Pleasure+': ['Drum', 'XTEC', 'Platinum'],
                    'Maestro Edge 110': ['Drum', 'Disc'],
                    'Destini 125': ['LX', 'VX', 'XTEC']
                },
                'Yamaha': {
                    'Fascino 125': ['Drum', 'Disc', 'Hybrid'],
                    'RayZR 125': ['Drum', 'Disc', 'Street Rally']
                },
                'Aprilia': {
                    'SR 160': ['Standard', 'Race'],
                    'SXR 160': ['Standard']
                }
            }
        ),
        VehicleTypeSpec(
            'Electric Motorcycle', VehicleCategory.twoWheeler, {
                'Revolt': {
                    'RV400': ['Standard', 'BRZ'],
                    'RV1': ['Standard', 'RV1+']
                },
                'Ultraviolette': {'F77': ['Mach 2', 'Recon', 'Space Edition']},
                'Tork': {'Kratos': ['R', 'X']},
                'Oben': {'Rorr': ['Standard', 'EZ']},
                'Matter': {'Aera': ['5000', '5000+']}
            }
        ),
        VehicleTypeSpec(
            'Electric Scooter', VehicleCategory.twoWheeler, {
                'Ola Electric': {
                    'S1 Pro': ['Gen 2', 'Gen 3'],
                    'S1 Air': ['Standard'],
                    'S1 X': ['2 kWh', '3 kWh', '4 kWh']
                },
                'Ather': {
                    '450X': ['2.9 kWh', '3.7 kWh'],
                    '450S': ['Standard'],
                    'Rizta': ['S', 'Z']
                },
                'TVS': {'iQube': ['Standard', 'S', 'ST']},
                'Bajaj': {'Chetak': ['Urbane', 'Premium', '3201']},
                'Hero Vida': {'V1': ['Plus', 'Pro']},
                'Ampere': {'Magnus': ['EX', 'Pro'], 'Primus': ['Standard']},
                'Okinawa': {'Praise': ['Pro', 'Standard'], 'Ridge': ['Plus', 'Standard']}
            }
        ),
        VehicleTypeSpec(
            'Moped', VehicleCategory.twoWheeler, {
                'TVS': {
                    'XL100': ['Standard', 'Comfort', 'Heavy Duty', 'Win Edition']
                },
                'Hero': {'Eco Deluxe': ['Standard']}
            }
        )
    ];

final List<VehicleTypeSpec> _fourWheelerTypes = [
        VehicleTypeSpec(
            'Hatchback', VehicleCategory.fourWheeler, {
                'Maruti Suzuki': {
                    'Swift': ['LXI', 'VXI', 'ZXI', 'ZXI+'],
                    'Baleno': ['Sigma', 'Delta', 'Zeta', 'Alpha'],
                    'WagonR': ['LXI', 'VXI', 'ZXI'],
                    'Alto K10': ['STD', 'LXI', 'VXI', 'VXI+']
                },
                'Hyundai': {
                    'i20': ['Era', 'Magna', 'Sportz', 'Asta'],
                    'Grand i10 Nios': ['Era', 'Magna', 'Sportz', 'Asta']
                },
                'Tata': {
                    'Tiago': ['XE', 'XM', 'XT', 'XZ+'],
                    'Altroz': ['XE', 'XM', 'XT', 'XZ+']
                }
            }
        ),
        VehicleTypeSpec(
            'Sedan', VehicleCategory.fourWheeler, {
                'Honda': {
                    'City': ['SV', 'V', 'VX', 'ZX'],
                    'Amaze': ['E', 'S', 'VX']
                },
                'Hyundai': {'Verna': ['EX', 'S', 'SX', 'SX(O)']},
                'Maruti Suzuki': {'Dzire': ['LXI', 'VXI', 'ZXI', 'ZXI+']},
                'Skoda': {'Slavia': ['Active', 'Ambition', 'Style']}
            }
        ),
        VehicleTypeSpec(
            'SUV', VehicleCategory.fourWheeler, {
                'Tata': {
                    'Nexon': ['XE', 'XM', 'XT', 'XZ+'],
                    'Punch': ['Pure', 'Adventure', 'Accomplished'],
                    'Harrier': ['XE', 'XM', 'XT', 'XZ+'],
                    'Safari': ['XE', 'XM', 'XT', 'XZ+']
                },
                'Hyundai': {
                    'Creta': ['E', 'EX', 'S', 'SX', 'SX(O)'],
                    'Venue': ['E', 'S', 'SX', 'SX(O)'],
                    'Exter': ['EX', 'S', 'SX', 'SX(O)']
                },
                'Mahindra': {
                    'Scorpio': ['S', 'S11', 'N Z8'],
                    'Thar': ['AX', 'LX', 'Roxx'],
                    'XUV700': ['MX', 'AX3', 'AX5', 'AX7'],
                    'Bolero': ['B4', 'B6', 'B6(O)']
                },
                'Kia': {
                    'Seltos': ['HTE', 'HTK', 'HTX', 'GTX'],
                    'Sonet': ['HTE', 'HTK', 'HTX', 'GTX']
                },
                'Maruti Suzuki': {'Brezza': ['LXI', 'VXI', 'ZXI', 'ZXI+']}
            }
        ),
        VehicleTypeSpec(
            'MUV / MPV', VehicleCategory.fourWheeler, {
                'Maruti Suzuki': {'Ertiga': ['LXI', 'VXI', 'ZXI', 'ZXI+']},
                'Toyota': {
                    'Innova': ['Crysta GX', 'Crysta VX', 'Hycross G', 'Hycross ZX']
                },
                'Kia': {'Carens': ['Premium', 'Prestige', 'Luxury']}
            }
        ),
        VehicleTypeSpec(
            'Electric Car', VehicleCategory.fourWheeler, {
                'Tata': {
                    'Nexon EV': ['Creative', 'Fearless', 'Empowered'],
                    'Tiago EV': ['XE', 'XT', 'XZ+']
                },
                'MG': {'ZS EV': ['Excite', 'Exclusive'], 'Comet EV': ['Pace', 'Play', 'Plush']},
                'Mahindra': {'XUV400': ['EC', 'EL']},
                'Hyundai': {'Kona Electric': ['Premium', 'Premium Dual Tone']}
            }
        )
    ];

final List<CatalogueEntry> _fourWheelerServices = [
        CatalogueEntry('General Inspection', 150.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Engine Oil Change', 300.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Oil Filter Replacement', 150.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Air Filter Cleaning', 80.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Air Filter Replacement', 200.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Battery Check & Terminal Clean', 120.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Brake Adjustment', 150.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Washing & Polishing', 250.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Wheel Alignment', 600.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Wheel Balancing', 400.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Tyre Rotation', 350.0, VehicleCategory.fourWheeler),
        CatalogueEntry('AC Service & Gas Top-up', 1800.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Coolant Flush', 900.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Brake Pad Replacement', 1200.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Suspension Check', 800.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Cabin Filter Replacement', 550.0, VehicleCategory.fourWheeler)
    ];

final List<CatalogueEntry> _twoWheelerServices = [
        _e('General Service', 399.0),
        _e('Basic Service', 499.0),
        _e('Full Service', 799.0),
        _e('Engine Oil Change', 150.0),
        _e('Engine Oil Change + General Checkup', 299.0),
        _e('Oil Filter Replacement', 100.0),
        _e('Air Filter Cleaning', 100.0),
        _e('Air Filter Replacement', 100.0),
        _e('Spark Plug Replacement', 100.0),
        _e('Spark Plug Cleaning', 80.0),
        _e('Carburetor Cleaning', 300.0),
        _e('Fuel Injector Cleaning', 400.0),
        _e('Throttle Body Cleaning', 350.0),
        _e('Chain Cleaning', 150.0),
        _e('Chain Lubrication', 100.0),
        _e('Chain Cleaning & Lubrication', 200.0),
        _e('Chain Adjustment', 150.0),
        _e('Chain Sprocket Replacement – Labour', 300.0),
        _e('Clutch Adjustment', 100.0),
        _e('Clutch Plate Replacement – Labour', 500.0),
        _e('Brake Adjustment', 100.0),
        _e('Front Brake Service', 200.0),
        _e('Rear Brake Service', 200.0),
        _e('Brake Pad Replacement – Labour', 150.0),
        _e('Brake Shoe Replacement – Labour', 150.0),
        _e('Brake Disc Replacement – Labour', 300.0),
        _e('Brake Fluid Replacement', 150.0),
        _e('Brake Bleeding', 150.0),
        _e('Front Wheel Alignment', 150.0),
        _e('Wheel Balancing', 150.0),
        _e('Tyre Removal/Fitting – Per Wheel', 100.0),
        _e('Tubeless Puncture Repair', 80.0),
        _e('Tube Puncture Repair', 80.0),
        _e('Tyre Replacement – Labour', 100.0),
        _e('Battery Checkup', 100.0),
        _e('Battery Replacement – Labour', 150.0),
        _e('Battery Charging', 150.0),
        _e('Self Starter Repair – Labour', 300.0),
        _e('Starter Motor Service', 400.0),
        _e('Horn Repair – Labour', 150.0),
        _e('Headlight Repair – Labour', 150.0),
        _e('Indicator Repair – Labour', 150.0),
        _e('Wiring Checkup', 250.0),
        _e('Electrical Diagnosis', 300.0),
        _e('ECU/OBD Scanning', 300.0),
        _e('Charging System Check', 200.0),
        _e('Clutch Cable Replacement – Labour', 100.0),
        _e('Accelerator Cable Replacement – Labour', 100.0),
        _e('Brake Cable Replacement – Labour', 100.0),
        _e('Front Fork Service – Labour', 500.0),
        _e('Front Fork Oil Change – Labour', 300.0),
        _e('Rear Shock Absorber Replacement – Labour', 400.0),
        _e('Steering Cone Set Replacement – Labour', 500.0),
        _e('Wheel Bearing Replacement – Labour', 300.0),
        _e('Swing Arm Bush Replacement – Labour', 400.0),
        _e('Engine Mount Check', 200.0),
        _e('Engine Mount Replacement – Labour', 400.0),
        _e('Coolant Replacement', 200.0),
        _e('Coolant Flush', 300.0),
        _e('Engine Diagnosis', 300.0),
        _e('Engine Tuning', 400.0),
        _e('Engine Overhaul – Labour', 2500.0),
        _e('Clutch Overhaul – Labour', 800.0),
        _e('Gearbox Repair – Labour', 1000.0),
        _e('Gear Shifting Adjustment', 150.0),
        _e('Kick Starter Repair', 250.0),
        _e('Silencer Cleaning', 250.0),
        _e('Silencer Repair – Labour', 300.0),
        _e('Exhaust System Check', 150.0),
        _e('Washing', 100.0),
        _e('Foam Wash', 150.0),
        _e('Premium Wash', 250.0),
        _e('Bike Cleaning & Polishing', 300.0),
        _e('Full Bike Detailing', 699.0),
        _e('Chain Deep Cleaning', 250.0),
        _e('Rust Removal', 300.0),
        _e('Plastic Polish', 200.0),
        _e('Headlight Restoration', 250.0),
        _e('Paint Touch-up – Small', 300.0),
        _e('Dent Repair – Small', 400.0),
        _e('PDI / Vehicle Inspection', 299.0),
        _e('Used Bike Inspection', 499.0),
        _e('Complete Bike Inspection', 399.0),
        _e('Pickup & Drop – Local', 150.0),
        _e('Roadside Assistance', 250.0),
        _e('Towing – Starting Price', 500.0),
        _e('Emergency Breakdown Inspection', 300.0),
        _e('Engine Oil Drain & Refill', 150.0),
        _e('Engine Oil Leak Inspection', 200.0),
        _e('Engine Oil Leak Repair – Labour', 400.0),
        _e('Oil Strainer Cleaning', 200.0),
        _e('Crankcase Cleaning', 300.0),
        _e('Valve Clearance Adjustment', 400.0),
        _e('Valve Inspection', 250.0),
        _e('Valve Seal Replacement – Labour', 700.0),
        _e('Cylinder Head Inspection', 500.0),
        _e('Cylinder Head Repair – Labour', 1000.0),
        _e('Piston Replacement – Labour', 1500.0),
        _e('Piston Ring Replacement – Labour', 1500.0),
        _e('Cylinder Kit Replacement – Labour', 1200.0),
        _e('Camshaft Inspection', 300.0),
        _e('Camshaft Replacement – Labour', 600.0),
        _e('Timing Chain Replacement – Labour', 700.0),
        _e('Timing Chain Adjustment', 250.0),
        _e('Tappet Adjustment', 350.0),
        _e('Engine Compression Test', 300.0),
        _e('Engine Noise Diagnosis', 300.0),
        _e('Engine Vibration Diagnosis', 300.0),
        _e('Engine Starting Problem Diagnosis', 300.0),
        _e('Overheating Diagnosis', 300.0),
        _e('Engine Cooling System Check', 200.0),
        _e('Radiator Cleaning', 400.0),
        _e('Radiator Repair – Labour', 500.0),
        _e('Radiator Fan Check', 200.0),
        _e('Thermostat Replacement – Labour', 300.0),
        _e('Fuel Tank Cleaning', 400.0),
        _e('Fuel Line Cleaning', 200.0),
        _e('Fuel Pump Check', 250.0),
        _e('Fuel Pump Replacement – Labour', 400.0),
        _e('Fuel Injector Removal & Fitting', 300.0),
        _e('Fuel Injector Cleaning – Ultrasonic', 500.0),
        _e('Carburetor Overhaul', 500.0),
        _e('Carburetor Tuning', 250.0),
        _e('Choke Repair', 150.0),
        _e('Throttle Cable Adjustment', 100.0),
        _e('Clutch Cable Adjustment', 100.0),
        _e('Clutch Cable Replacement', 150.0),
        _e('Clutch Plate Inspection', 250.0),
        _e('Clutch Plate Replacement', 600.0),
        _e('Clutch Housing Inspection', 300.0),
        _e('Gearbox Oil Change', 150.0),
        _e('Gearbox Oil Leak Inspection', 200.0),
        _e('Gearbox Oil Seal Replacement – Labour', 400.0),
        _e('Gear Shifter Repair', 250.0),
        _e('Gear Lever Replacement – Labour', 150.0),
        _e('Kick Starter Replacement – Labour', 250.0),
        _e('Kick Starter Gear Repair', 400.0),
        _e('Front Brake Adjustment', 100.0),
        _e('Rear Brake Adjustment', 100.0),
        _e('Front Brake Caliper Cleaning', 250.0),
        _e('Rear Brake Caliper Cleaning', 250.0),
        _e('Brake Caliper Overhaul – Labour', 500.0),
        _e('Brake Master Cylinder Service', 400.0),
        _e('Brake Master Cylinder Replacement – Labour', 500.0),
        _e('Brake Hose Replacement – Labour', 250.0),
        _e('Brake Disc Cleaning', 150.0),
        _e('Brake Disc Inspection', 100.0),
        _e('Brake Disc Skimming', 300.0),
        _e('Brake Pad Cleaning', 100.0),
        _e('Brake Shoe Cleaning', 100.0),
        _e('ABS Diagnosis', 400.0),
        _e('ABS Sensor Check', 250.0),
        _e('ABS Sensor Replacement – Labour', 300.0),
        _e('ABS Ring Inspection', 200.0),
        _e('Front Wheel Removal & Fitting', 150.0),
        _e('Rear Wheel Removal & Fitting', 200.0),
        _e('Wheel Bearing Inspection', 150.0),
        _e('Front Fork Inspection', 200.0),
        _e('Front Fork Oil Seal Replacement – Labour', 600.0),
        _e('Fork Oil Replacement', 350.0),
        _e('Fork Alignment', 250.0),
        _e('Rear Suspension Inspection', 200.0),
        _e('Rear Shock Absorber Service', 500.0),
        _e('Swing Arm Inspection', 200.0),
        _e('Swing Arm Service', 400.0),
        _e('Steering Bearing Inspection', 200.0),
        _e('Steering Cone Adjustment', 200.0),
        _e('Steering Cone Replacement – Labour', 500.0),
        _e('Handlebar Alignment', 150.0),
        _e('Handlebar Replacement – Labour', 200.0),
        _e('Side Stand Repair', 150.0),
        _e('Main Stand Repair', 200.0),
        _e('Side Stand Switch Check', 150.0),
        _e('Chain Sprocket Inspection', 100.0),
        _e('Chain Slack Adjustment', 100.0),
        _e('Chain Sprocket Kit Replacement – Labour', 400.0),
        _e('Chain Rust Removal', 200.0),
        _e('Chain Deep Cleaning & Lubrication', 300.0),
        _e('Tubeless Tyre Repair', 80.0),
        _e('Tube Replacement – Labour', 100.0),
        _e('Tyre Valve Replacement', 80.0),
        _e('Tyre Pressure Check', 50.0),
        _e('Nitrogen Air Filling', 100.0),
        _e('Alloy Wheel Inspection', 150.0),
        _e('Alloy Wheel Repair – Labour', 500.0),
        _e('Wheel Rim Alignment', 300.0),
        _e('Battery Voltage Check', 100.0),
        _e('Battery Terminal Cleaning', 100.0),
        _e('Battery Charging & Testing', 200.0),
        _e('Battery Drain Diagnosis', 300.0),
        _e('Alternator Check', 250.0),
        _e('Rectifier Check', 250.0),
        _e('Rectifier Replacement – Labour', 300.0),
        _e('Stator Coil Check', 300.0),
        _e('Stator Coil Replacement – Labour', 500.0),
        _e('Ignition Coil Check', 200.0),
        _e('Ignition Coil Replacement – Labour', 300.0),
        _e('Spark Plug Cap Replacement – Labour', 150.0),
        _e('Starter Relay Replacement – Labour', 200.0)
    ];

final List<CatalogueEntry> _allSpares = [
        
        CatalogueEntry('Clutch Cable', 150.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Accelerator Cable', 130.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Throttle Assembly', 400.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Speedometer', 1200.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Speedometer Gear', 300.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Odometer Cable', 150.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Digital Meter', 2000.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Chain Sprocket Kit', 1400.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Brake Shoe Set', 450.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Clutch Plate Set', 900.0, VehicleCategory.twoWheeler),
        
        CatalogueEntry('Brake Pad Set', 2200.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Brake Disc Rotor', 3500.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Cabin Air Filter', 650.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Wiper Blade Set', 800.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Radiator Hose', 1100.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Clutch Kit', 8500.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Shock Absorber', 3200.0, VehicleCategory.fourWheeler),
        
        CatalogueEntry('Battery', 2500.0, VehicleCategory.both),
        CatalogueEntry('Headlight Bulb', 250.0, VehicleCategory.both),
        CatalogueEntry('Indicator Buzzer', 80.0, VehicleCategory.both),
        CatalogueEntry('Flasher Relay', 120.0, VehicleCategory.both),
        CatalogueEntry('Wiring Harness', 800.0, VehicleCategory.both),
        CatalogueEntry('Horn', 350.0, VehicleCategory.both)
    ];

final List<CatalogueEntry> _allLubes = [
        CatalogueEntry('Engine Oil 1L (Mineral)', 350.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Engine Oil 1L (Semi Synthetic)', 600.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Engine Oil 1L (Fully Synthetic)', 900.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Fork Oil 500ml', 320.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Chain Lube Spray', 280.0, VehicleCategory.twoWheeler),
        CatalogueEntry('Engine Oil 3.5L (Semi Synthetic)', 2100.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Engine Oil 4L (Fully Synthetic)', 3400.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Gear Oil 1L', 550.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Coolant 1L', 420.0, VehicleCategory.fourWheeler),
        CatalogueEntry('Brake Fluid DOT 4', 380.0, VehicleCategory.both),
        CatalogueEntry('Grease 500g', 220.0, VehicleCategory.both)
    ];
