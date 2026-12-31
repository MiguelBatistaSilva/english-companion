import Darwin
import os

enum MemoryMeter {
    static func summary() -> String {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size
        )
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return "indisponível" }
        let used = Double(info.phys_footprint) / 1_048_576
        let free = Double(os_proc_available_memory()) / 1_048_576
        return String(format: "%.0f MB em uso, %.0f MB livres até o limite", used, free)
    }
}
