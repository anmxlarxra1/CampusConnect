import Foundation
import Observation

@MainActor
@Observable
final class EditProfileViewModel {
    static let bioLimit = 160

    var fullName: String
    var department: String
    var academicYear: Int
    var bio: String
    var newAvatarData: Data?
    let currentAvatarUrl: String?

    private(set) var isSaving = false
    var errorMessage: String?

    private let original: Profile
    private let backend: any CampusBackend
    private let session: AppSession

    init(profile: Profile, backend: any CampusBackend, session: AppSession) {
        original = profile
        fullName = profile.fullName
        department = profile.department
        academicYear = profile.academicYear
        bio = profile.bio
        currentAvatarUrl = profile.avatarUrl
        self.backend = backend
        self.session = session
    }

    var nameError: String? { Validators.fullName(fullName) }

    var hasChanges: Bool {
        newAvatarData != nil || fullName.trimmed != original.fullName || department != original.department
            || academicYear != original.academicYear || bio.trimmed != original.bio
    }

    var canSave: Bool { hasChanges && nameError == nil && bio.count <= Self.bioLimit && !isSaving }

    func save() async -> Profile? {
        guard canSave else { return nil }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            var avatarUrl: String?
            if let newAvatarData {
                guard let jpeg = ImageProcessing.preparedJPEG(from: newAvatarData, maxDimension: 600) else { throw AppError.invalidImage }
                avatarUrl = try await backend.uploadImage(jpeg, bucket: .avatars, userId: original.id)
            }
            let updated = try await backend.updateProfile(id: original.id, with: ProfileUpdate(
                fullName: fullName.trimmed, department: department, academicYear: academicYear,
                bio: bio.trimmed, avatarUrl: avatarUrl
            ))
            session.updateCurrentProfile(updated)
            return updated
        } catch {
            errorMessage = AppError.message(for: error)
            return nil
        }
    }
}
